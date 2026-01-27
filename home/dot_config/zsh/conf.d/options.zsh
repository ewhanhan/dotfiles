# === SHELL OPTIONS ===
# History (extends Zim's environment module defaults)
HISTSIZE=100000
SAVEHIST=50000
setopt EXTENDED_HISTORY        # save timestamp + duration: ": 1704931200:3;cmd"
setopt HIST_EXPIRE_DUPS_FIRST  # purge duplicates first when history exceeds SAVEHIST
# Globbing
setopt GLOB_DOTS               # include dotfiles in glob expansion (cd <TAB> shows .config)
setopt EXTENDED_GLOB           # enable ^, ~, # glob operators (ls *.log~error.log)
