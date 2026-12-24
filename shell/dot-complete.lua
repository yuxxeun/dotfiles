-- dotfiles · Tab completion for `dot` in cmd.exe (Clink loads every .lua in shell\).
--
--   dot <Tab>              the recipes in the justfile, with their description
--   dot theme <Tab>        theme names from config/themes.json
--   dot stack <Tab>        stacks from packages/stacks.txt, and list | upgrade | rm | auto | manager
--   dot logo-redo --<Tab>  photo2logo.py's options; --style <Tab> its styles
--   dot edit <Tab>         the configs `dot edit` opens
-- Everything is read from the repo when cmd starts, so new recipes, themes and stacks show up
-- without touching this file.
if not clink or not clink.argmatcher then return end

local dot = os.getenv("DOTFILES") or ((os.getenv("USERPROFILE") or "") .. "\\dotfiles")

local function lines(rel)
  local f = io.open(dot .. "\\" .. rel, "r")
  if not f then return function() return nil end end
  local it = f:lines()
  return function()
    local l = it()
    if not l then f:close() end
    return l
  end
end

local function read(rel)
  local f = io.open(dot .. "\\" .. rel, "r")
  if not f then return "" end
  local s = f:read("*a")
  f:close()
  return s
end

-- argmatcher with plain words; `loop` lets the same list repeat (dot stack node bun go)
local function words(list, loop)
  local m = clink.argmatcher():addarg(list)
  if loop then m:loop(1) end
  return m:nofiles()
end

-- justfile: "# comment" lines above "name args:" lines -------------------------------------
local recipes, descriptions = {}, {}
do
  local comment
  for l in lines("justfile") do
    local c = l:match("^#%s*(.-)%s*$")
    -- a recipe line: "name args:" (args may have defaults: name="x"); not "var := value"
    local name = not l:find(":=", 1, true) and l:match(":%s*[%w%s%-]*$") and l:match("^([%a][%w%-]*)")
    if c and not c:match("^[─%-=]") then
      comment = c
    elseif name and l:sub(1, 1) ~= " " then
      if name ~= "default" and name ~= "set" then
        table.insert(recipes, name)
        descriptions[name] = comment
      end
      comment = nil
    elseif l == "" then
      comment = nil
    end
  end
end

-- themes, in file order ----------------------------------------------------------------------
local themes = {}
for key in read("config\\themes.json"):gmatch('\n  "([%w%-]+)"%s*:%s*{') do table.insert(themes, key) end

-- stacks ------------------------------------------------------------------------------------
local stacks = {}
for _, file in ipairs({ "packages\\stacks.txt", "packages\\custom.local" }) do
  for l in lines(file) do
    local name = l:match("^%[([^%]%s]+)%]")
    if name then table.insert(stacks, name) end
  end
end
local stack_words = { "list", "upgrade", "rm", "auto", "manager" }
for _, s in ipairs(stacks) do table.insert(stack_words, s) end

-- `dot edit` targets, from the recipe's comment ("open a config: prompt | theme | ...") -------
local edit_targets = {}
for w in (descriptions["edit"] or ""):gsub("^.-:", ""):gmatch("[%w%-]+") do table.insert(edit_targets, w) end

-- photo2logo.py options --------------------------------------------------------------------
local styles = {}
for name in read("fastfetch\\photo2logo.py"):gmatch('\n    "([%w]+)":%s+%(') do table.insert(styles, name) end
local function logo_flags()
  return {
    "--style" .. words(#styles > 0 and styles or { "natural", "retro", "pico8", "gameboy", "theme", "synthwave", "grey", "ask" }),
    "--rows" .. words({ "14", "18", "22" }),
    "--zoom" .. words({ "1.2", "1.3", "1.5" }),
    "--colors" .. words({ "8", "16" }),
    "--smooth" .. words({ "0", "1", "2" }),
    "--vivid", "--x", "--y", "--cols", "--cell", "--sharp", "--tones",
    "--round", "--fine", "--grey",
  }
end
local logo_redo = clink.argmatcher():addflags(logo_flags()):nofiles()
-- dot logo <photo> [options]: a file first, then the options
local logo = clink.argmatcher():addarg(clink.filematches):addflags(logo_flags())

-- per recipe: what comes after it ----------------------------------------------------------
local after = {
  theme = words(themes),
  stack = words(stack_words, true),
  edit = words(edit_targets),
  ["font-size"] = words({ "auto", "12", "13", "14", "15", "16", "18" }),
  ["window-size"] = words({ "auto", "110x20", "125x20", "125x30", "140x35" }),
  ["logo-style"] = words({ "iblis", "kucing", "synthwave" }),
  ["logo-redo"] = logo_redo,
  logo = logo,
  ["logo-grey"] = logo,
  identity = words({ "list", "add", "use", "rm" }),
}

local first = {}
for _, name in ipairs(recipes) do
  table.insert(first, after[name] and (name .. after[name]) or name)
end

for _, cmd in ipairs({ "dot", "just" }) do
  local m = clink.argmatcher(cmd):addarg(first):nofiles()
  if m.adddescriptions then
    local d = {}
    for name, text in pairs(descriptions) do if text then d[name] = text end end
    m:adddescriptions(d)
  end
end
