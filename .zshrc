# If you come from bash you might have to change your $PATH.
# export PATH=$HOME/bin:/usr/local/bin:$PATH
export PATH="$HOME/bin:$HOME/.local/bin:$PATH"
typeset -U path

# # # # # #
# ALIASES #
# # # # # #
alias ipaddr="curl http://ipecho.net/plain; echo"
alias gavinisdumb='yes "gavin is dumb"'
alias la="ls -a"
alias ll="ls -l"
alias matrix="unimatrix -f -s 92 -l kknnsss"
# alias neofetch="neofetch --memory_percent on --memory_unit gib --refresh_rate on --colors 2 7 4 3 7 7 --block_range 0 7 --block_width 5 --block_height 1"
alias actf="genact --speed-factor 30"
alias acts="genact --speed-factor 2"
alias gcc="g++ -B/usr/bin -w -std=c++11 -O2 -pedantic -Wfloat-equal -o a.out"
alias zoxidelist="zoxide query -l -s"
alias renamecases="python ~/.config/usacotcrename.py"
# debug
alias gccsa="gcc -fsanitize=address"
alias gccsu="gcc -fsanitize=undefined"
# java checkstyle
[ -f ~/bin/checkstyle-13.0.0-all.jar ] && alias checkstyle="java -jar ~/bin/checkstyle-13.0.0-all.jar"
# mars for mips asm
[ -f ~/bin/mars.jar ] && alias mars="java -jar ~/bin/mars.jar nc"

# IF USING NVIM OR VIM
alias vi="nvim"
alias vir="nvim -R"
alias i="nvim"

# Codex misses herdr's Kitty graphics support when checking /pets.
if [[ -o interactive && $OSTYPE == linux* && $TERM_PROGRAM == herdr && $HERDR_ENV == 1 && -z $TMUX$ZELLIJ ]]; then
  codex() {
    if [[ -t 0 && -t 1 ]]; then
      KITTY_WINDOW_ID=${KITTY_WINDOW_ID:-1} command codex "$@"
    else
      command codex "$@"
    fi
  }
fi

# usage: open box-pc's usage-history page (per-process CPU/GPU/RAM/disk) in
# the browser. The page needs a secret key in its URL. On box-pc the key is
# read from its file; on any other tailnet machine it is fetched from box-pc
# over ssh each time, so a rotated key keeps working with nothing to update.
usage() {
  local f=~/.config/usage-history/view-token key
  if [[ -r $f ]]; then
    key=$(<$f)
  else
    key=$(ssh bxshan@box-pc 'cat ~/.config/usage-history/view-token')
  fi
  [[ -n $key ]] || { echo "usage: could not read the view key from box-pc" >&2; return 1; }
  local url="https://box-pc.tail6c75c6.ts.net/?key=$key"
  if [[ $OSTYPE == darwin* ]]; then
    open "$url"
  else
    # Shells started by herdr, tmux or ssh do not carry the desktop session's
    # variables (WAYLAND_DISPLAY and friends), and xdg-open then finds no
    # browser. Borrow them from the systemd user session, which has them
    # whenever the desktop is up.
    local -a sess
    [[ -n $WAYLAND_DISPLAY$DISPLAY ]] || sess=(${(f)"$(systemctl --user show-environment 2>/dev/null | grep -E '^(WAYLAND_DISPLAY|DISPLAY|DBUS_SESSION_BUS_ADDRESS|HYPRLAND_INSTANCE_SIGNATURE)=')"})
    env $sess xdg-open "$url" >/dev/null
    # Chrome adds the tab to a window it already has, which is often on
    # another workspace, so nothing seems to happen. On Hyprland, jump to the
    # window once the page has loaded and its title has appeared (up to 3 s).
    if command -v hyprctl >/dev/null; then
      local i
      for i in 1 2 3 4 5 6; do
        sleep 0.5
        # Hyprland's pattern must match the whole title, hence the ".*".
        [[ $(env $sess hyprctl dispatch focuswindow 'title:Usage history.*' 2>/dev/null) == ok ]] && break
      done
    fi
    return 0
  fi
}

# todo: open the weekplan grid (the weekly planner that lives on box-pc) from
# any other machine, over ssh; the other machine keeps no copy. box-pc runs
# its own ~/.local/bin/todo directly, so the function is only defined where
# that file is missing. Tailscale first; ssh exits with 255 only when it can't
# connect (any other code is the grid's own), and only then is the Cloudflare
# tunnel host box-pc-cf tried. `-t` gives the full-screen grid a terminal.
if [[ ! -x ~/.local/bin/todo ]]; then
  todo() {
    ssh -t bxshan@box-pc /home/bxshan/.local/bin/todo "$@"
    local rc=$?
    if (( rc == 255 )); then
      print -u2 "todo: box-pc not reachable over Tailscale; trying box-pc-cf"
      ssh -t box-pc-cf /home/bxshan/.local/bin/todo "$@"
      rc=$?
    fi
    return $rc
  }
fi

# gh copilot aliases (only if gh + the copilot extension are installed & authed)
command -v gh >/dev/null 2>&1 && gh extension list 2>/dev/null | grep -q "copilot" && eval "$(gh copilot alias -- zsh)"

# FOR NEOVIDE
# alias vi="neovide --neovim-bin /opt/homebrew/bin/nvim"

# files rename for competitest plugin:
# [letter]_["input" or "output"][num].txt -> [letter].[num].["in"/"out"]
move_test_cases() {
  local dir="$1"

  if [[ ! -d "$dir" ]]; then
    echo "Directory does not exist: $dir"
    return 1
  fi

  setopt null_glob

  for file in "$dir"/*.txt; do
    local filename="${file:t}"  # Gets just the filename from the path

    if [[ "$filename" =~ '^([a-zA-Z])_(input|output)([0-9]+)\.txt$' ]]; then
      local letter="${match[1]}"
      local type="${match[2]}"
      local num="${match[3]}"
      local newtype

      if [[ "$type" == "input" ]]; then
        newtype="in"
      else
        newtype="out"
      fi

      local newname="${letter}.${newtype}.${num}"
      mv "$file" "$dir/$newname"
      echo "Moved: $filename → $newname"
    fi
  done

  unsetopt null_glob
}


# Path to your oh-my-zsh installation.
export ZSH="$HOME/.oh-my-zsh"

# Set name of the theme to load --- if set to "random", it will
# load a random theme each time oh-my-zsh is loaded, in which case,
# to know which specific one was loaded, run: echo $RANDOM_THEME
# See https://github.com/ohmyzsh/ohmyzsh/wiki/Themes

ZSH_THEME=""   # empty: oh-my-zsh sets no prompt; starship handles it (see end of file)

# Set list of themes to pick from when loading at random
# Setting this variable when ZSH_THEME=random will cause zsh to load
# a theme from this variable instead of looking in $ZSH/themes/
# If set to an empty array, this variable will have no effect.
# ZSH_THEME_RANDOM_CANDIDATES=( "robbyrussell" "agnoster" )

# Uncomment the following line to use case-sensitive completion.
# CASE_SENSITIVE="true"

# Uncomment the following line to use hyphen-insensitive completion.
# Case-sensitive completion must be off. _ and - will be interchangeable.
# HYPHEN_INSENSITIVE="true"

# Uncomment one of the following lines to change the auto-update behavior
# zstyle ':omz:update' mode disabled  # disable automatic updates
# zstyle ':omz:update' mode auto      # update automatically without asking
# zstyle ':omz:update' mode reminder  # just remind me to update when it's time

# Uncomment the following line to change how often to auto-update (in days).
# zstyle ':omz:update' frequency 13

# Uncomment the following line if pasting URLs and other text is messed up.
# DISABLE_MAGIC_FUNCTIONS="true"

# Uncomment the following line to disable colors in ls.
# DISABLE_LS_COLORS="true"

# Uncomment the following line to disable auto-setting terminal title.
# DISABLE_AUTO_TITLE="true"

# Uncomment the following line to enable command auto-correction.
# ENABLE_CORRECTION="true"

# Uncomment the following line to display red dots whilst waiting for completion.
# You can also set it to another string to have that shown instead of the default red dots.
# e.g. COMPLETION_WAITING_DOTS="%F{yellow}waiting...%f"
# Caution: this setting can cause issues with multiline prompts in zsh < 5.7.1 (see #5765)
# COMPLETION_WAITING_DOTS="true"

# Uncomment the following line if you want to disable marking untracked files
# under VCS as dirty. This makes repository status check for large repositories
# much, much faster.
# DISABLE_UNTRACKED_FILES_DIRTY="true"

# Uncomment the following line if you want to change the command execution time
# stamp shown in the history command output.
# You can set one of the optional three formats:
# "mm/dd/yyyy"|"dd.mm.yyyy"|"yyyy-mm-dd"
# or set a custom format using the strftime function format specifications,
# see 'man strftime' for details.
HIST_STAMPS="mmddyyyy"

# Would you like to use another custom folder than $ZSH/custom?
# ZSH_CUSTOM=/path/to/new-custom-folder

# Which plugins would you like to load?
# Standard plugins can be found in $ZSH/plugins/
# Custom plugins may be added to $ZSH_CUSTOM/plugins/
# Example format: plugins=(rails git textmate ruby lighthouse)
# Add wisely, as too many plugins slow down shell startup.
plugins=(
  git
  # occasionally annoying
  # zsh-autosuggestions # bound '`' key to accept suggestion
  zsh-syntax-highlighting
  # you-should-use
)

# Disable oh-my-zsh's async git prompt. It runs a background `git status` after
# every command and then forces `zle reset-prompt`, which makes starship redraw
# the whole prompt a SECOND time (the visible lag after a command finishes).
# starship already draws git and ZSH_THEME="", so this async work is unused.
# Keeps all git aliases; must be set before oh-my-zsh is sourced.
zstyle ':omz:alpha:lib:git' async-prompt no

# Pin the completion dump filename. oh-my-zsh names .zcompdump after $HOST, and
# conda overrides $HOST, which makes a second dump file fork off. Must be set
# before oh-my-zsh is sourced.
export ZSH_COMPDUMP="$HOME/.zcompdump-box-$ZSH_VERSION"

source $ZSH/oh-my-zsh.sh

# User configuration

# export MANPATH="/usr/local/man:$MANPATH"

# You may need to manually set your language environment
# already done in # EXCECUTE #
# export LANG=en_US.UTF-8

# Preferred editor for local and remote sessions
# if [[ -n $SSH_CONNECTION ]]; then
#   export EDITOR='vim'
# else
#   export EDITOR='mvim'
# fi

# Compilation flags
# export ARCHFLAGS="-arch x86_64"

# Set personal aliases, overriding those provided by oh-my-zsh libs,
# plugins, and themes. Aliases can be placed here, though oh-my-zsh
# users are encouraged to define aliases within the ZSH_CUSTOM folder.
# For a full list of active aliases, run `alias`.
#
# Example aliases
# alias zshconfig="mate ~/.zshrc"
# alias ohmyzsh="mate ~/.oh-my-zsh"

# >>> conda initialize >>>
# !! Contents within this block are managed by 'conda init' !!
# (paths made $HOME-relative so this works on both macOS and Linux)
__conda_setup="$("$HOME/miniconda3/bin/conda" 'shell.zsh' 'hook' 2> /dev/null)"
if [ $? -eq 0 ]; then
    eval "$__conda_setup"
else
    if [ -f "$HOME/miniconda3/etc/profile.d/conda.sh" ]; then
        . "$HOME/miniconda3/etc/profile.d/conda.sh"
    else
        export PATH="$HOME/miniconda3/bin:$PATH"
    fi
fi
unset __conda_setup
# <<< conda initialize <<<

# JAVA INIT #
if [[ "$OSTYPE" == darwin* ]]; then
  export JAVA_HOME="/Library/Java/JavaVirtualMachines/jdk-22.jdk/Contents/Home"
elif command -v javac >/dev/null 2>&1; then
  # Linux: derive JAVA_HOME from the resolved javac binary
  export JAVA_HOME="$(dirname "$(dirname "$(readlink -f "$(command -v javac)")")")"
fi
[ -n "$JAVA_HOME" ] && export PATH="$JAVA_HOME/bin:$PATH"
export CLASSPATH=".${CLASSPATH:+:$CLASSPATH}"

# # # # # #
# EXECUTE #
# # # # # #

# bindkey begin
# bindkey '`' autosuggest-accept # `
# bindkey end

command -v neofetch >/dev/null 2>&1 && neofetch --memory_percent on --memory_unit gib --refresh_rate on --colors 2 7 4 3 7 7 --block_range 0 7 --block_width 5 --block_height 1
# Homebrew (macOS /opt/homebrew, or Linuxbrew) — only if present
if [ -x /opt/homebrew/bin/brew ]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [ -x /home/linuxbrew/.linuxbrew/bin/brew ]; then
  eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
fi
conda activate box
command -v zoxide >/dev/null 2>&1 && eval "$(zoxide init --cmd cd zsh)"
# export LANG=zh_CN.UTF-8
#echo "\t启动！"
# cd src
# \ temporarily disabled

export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"  # This loads nvm
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"  # This loads nvm bash_completion

# bun completions
[ -s "$HOME/.bun/_bun" ] && source "$HOME/.bun/_bun"

# bun
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"

export CLAUDE_CODE_MAX_OUTPUT_TOKENS=100000

# Force conda box env python
export PATH="$HOME/miniconda3/envs/box/bin:$PATH"

# cargo
export PATH="$HOME/.cargo/bin:$PATH"

# Swallow unhandled F5–F12 escape sequences so their trailing `~` terminator
# doesn't self-insert at the prompt (^[[15~ etc. end in ~, the last printable
# ASCII char, which matches zsh's `"!"-"~" self-insert` catch-all binding).
for _seq in '^[[15~' '^[[17~' '^[[18~' '^[[19~' '^[[20~' '^[[21~' '^[[23~' '^[[24~'; do
  bindkey -s "$_seq" ''
done
unset _seq

# Export each command's total run time in whole milliseconds as CMD_DURATION_MS,
# for starship's custom.cmd_ms module (the experimental prompt shows total-ms; the
# default prompt ignores this var). Registered BEFORE starship init so this precmd
# runs first and the value is set when starship builds the prompt.
zmodload zsh/datetime
autoload -Uz add-zsh-hook
__cmd_ms_preexec() { __cmd_ms_start=$EPOCHREALTIME }
__cmd_ms_precmd() {
  if [[ -n $__cmd_ms_start ]]; then
    printf -v CMD_DURATION_MS '%.0f' $(( (EPOCHREALTIME - __cmd_ms_start) * 1000 ))
    export CMD_DURATION_MS
    unset __cmd_ms_start
  fi
}
add-zsh-hook preexec __cmd_ms_preexec
add-zsh-hook precmd __cmd_ms_precmd

# starship prompt (replaces the oh-my-zsh theme). Guarded so a missing starship
# binary leaves a working shell instead of erroring on every prompt.
command -v starship >/dev/null && eval "$(starship init zsh)"
export PATH="/Users/box/miniconda3/envs/box/bin:$PATH"
export PATH="/Library/TeX/texbin:$PATH"

# Clear xterm mouse/focus reporting at every prompt. When an ssh link dies while
# a remote TUI holds these modes, the reset never crosses the dead socket and
# THIS terminal stays in mouse-reporting mode -- clicks then arrive as
# ^[[<0;40;12M and focus changes as ^[[I / ^[[O, typed into the command line.
# (tmux with `mouse on` sets 1000/1002/1006 on the *client's* terminal, so an
# `ssh host` + `tmux attach` that drops strands them here.) Nothing needs these
# at a bare prompt: every TUI enables what it wants on startup, so clearing here
# restores the correct idle state and native terminal selection.
#   1000 click  1002 drag  1003 any-motion  1004 focus  1006/1015 coord encodings
_reset_mouse_reporting() {
  printf '\e[?1000l\e[?1002l\e[?1003l\e[?1004l\e[?1006l\e[?1015l'
}
autoload -Uz add-zsh-hook
add-zsh-hook precmd _reset_mouse_reporting

# Keep a copy of box-pc's Cloudflare tunnel URL outside ~/Documents for the
# launchd Rex forward (com.box.rex-boxpc-forward), which can't read the vault.
{ cp -f "$HOME/Documents/Obsidian Vault/.tunnel/boxpc-cf-url.txt" "$HOME/.cache/boxpc-cf-url.txt" 2>/dev/null; } &!
