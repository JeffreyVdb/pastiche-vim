local M = {}

function M.tbl_deep_extend(...)
  return vim.tbl_deep_extend("force", ...)
end

function M.is_string(value)
  return type(value) == "string"
end

function M.is_positive_integer(value)
  return type(value) == "number" and value > 0 and math.floor(value) == value
end

function M.slugify(value)
  local slug =
    tostring(value or "snippet"):lower():gsub("[^a-z0-9]+", "-"):gsub("^-+", ""):gsub("-+$", "")
  if slug == "" then
    return "snippet"
  end
  return slug
end

function M.is_uuid(value)
  if type(value) ~= "string" then
    return false
  end
  return value:match("^[0-9a-fA-F]+%-[0-9a-fA-F]+%-[0-9a-fA-F]+%-[0-9a-fA-F]+%-[0-9a-fA-F]+$")
    ~= nil
end

function M.join_lines(lines)
  return table.concat(lines or {}, "\n")
end

function M.without_nil_values(tbl)
  local result = {}
  for _, item in ipairs(tbl or {}) do
    if item ~= nil then
      result[#result + 1] = item
    end
  end
  return result
end

function M.trim(value)
  if type(value) ~= "string" then
    return value
  end
  return value:gsub("^%s+", ""):gsub("%s+$", "")
end

return M
