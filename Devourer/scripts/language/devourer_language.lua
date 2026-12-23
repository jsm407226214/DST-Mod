local DEVOURER_LANGUAGE = TUNING.DEVOURER_LANGUAGE
if DEVOURER_LANGUAGE == "auto" or DEVOURER_LANGUAGE == nil then
    local loc = require "languages/loc"
    local lan
    if loc and loc.IsLocalized() then
        lan = loc.CurrentLocale.code
    end
    if lan and (lan == "zh" or lan == "zhr") then
        DEVOURER_LANGUAGE = "_cn"
    else
        DEVOURER_LANGUAGE = "_en"
    end
end
-- DEVOURER_LANGUAGE = "_en"
modimport("scripts/language/devourer_strings" .. DEVOURER_LANGUAGE)
