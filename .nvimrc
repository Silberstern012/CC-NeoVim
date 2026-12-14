" ~/.nvimrc - CC Neovim config
set number
" Relative numbers are available with :set relativenumber, but absolute line
" numbers are easier to follow while editing in a small terminal.
set tabstop=2
set colorscheme=dracula
" Remaps
map H 0
map L $
map J 5j
map K 5k
map <leader>w :w<CR>
map <leader>q :q<CR>
imap jj <Esc>
vmap J 5j
vmap K 5k
