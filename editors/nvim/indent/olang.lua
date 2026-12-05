-- olang indentation as "olang format" writes it: a new line is a new statement at the indent of the line above, one
-- level deeper after a line that leaves a bracket open ("if c {", "f(a,", "x := ["), and one level back for a line
-- that starts by closing one ("}", "} else {", ")"). olang has no semicolons and no continuation lines, so nothing is
-- guessed from a missing ";" (as C's 'cindent' and 'smartindent' do).
if vim.b.did_indent then return end
vim.b.did_indent = true

vim.bo.indentexpr = "v:lua.require'olang.indent'.get(v:lnum)"
vim.bo.indentkeys = "0},0),0],!^F,o,O"
vim.bo.smartindent = false
vim.bo.cindent = false
vim.b.undo_indent = "setlocal inde< indk< si< cin<"
