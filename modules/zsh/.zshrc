# ~/.zshrc Interactive (non-)login

# enable profiling
if [[ -n $__zprof ]]; then
  zmodload zsh/zprof
fi

# define global var DOTFILESDIR
DOTFILESDIR=$(/bin/cat ${HOME}/.dotfiles-dir)

# enable local completions
fpath=($DOTFILESDIR/var/zsh-site-functions $fpath)

# load zsh_cached_init function
autoload -Uz zsh_cached_init

# Enable homebrew paths in macOS (before plugins, so brew completions and
# binaries like starship and zoxide are found)
if [[ "$OSTYPE" == darwin* ]]; then
  if (( $+commands[brew] )); then
    zsh_cached_init brew "brew shellenv"
  elif [ -x /opt/homebrew/bin/brew ]; then
    zsh_cached_init brew "/opt/homebrew/bin/brew shellenv"
  fi
fi

#
# Options (carried over from prezto's history and directory modules)
#

# history
setopt BANG_HIST              # Treat the '!' character specially during expansion.
setopt EXTENDED_HISTORY       # Write the history file in the ':start:elapsed;command' format.
setopt SHARE_HISTORY          # Share history between all sessions.
setopt HIST_EXPIRE_DUPS_FIRST # Expire a duplicate event first when trimming history.
setopt HIST_IGNORE_DUPS       # Do not record an event that was just recorded again.
setopt HIST_IGNORE_ALL_DUPS   # Delete an old recorded event if a new event is a duplicate.
setopt HIST_FIND_NO_DUPS      # Do not display a previously found event.
setopt HIST_IGNORE_SPACE      # Do not record an event starting with a space.
setopt HIST_SAVE_NO_DUPS      # Do not write a duplicate event to the history file.
setopt HIST_VERIFY            # Do not execute immediately upon history expansion.
setopt HIST_BEEP              # Beep when accessing non-existent history.
HISTFILE="${HISTFILE:-${ZDOTDIR:-$HOME}/.zsh_history}"
HISTSIZE=10000
SAVEHIST=$HISTSIZE
alias history-stat="history 0 | awk '{print \$2}' | sort | uniq -c | sort -n -r | head"

# directory
setopt AUTO_CD                # Auto changes to a directory without typing cd.
setopt AUTO_PUSHD             # Push the old directory onto the stack on cd.
setopt PUSHD_IGNORE_DUPS      # Do not store duplicates in the stack.
setopt PUSHD_SILENT           # Do not print the directory stack after pushd or popd.
setopt PUSHD_TO_HOME          # Push to home directory when no argument is given.
setopt CDABLE_VARS            # Change directory to a path stored in a variable.
setopt MULTIOS                # Write to multiple descriptors.
setopt EXTENDED_GLOB          # Use extended globbing syntax.
unsetopt CLOBBER              # Do not overwrite existing files with > and >>.
alias -- -='cd -'
for index ({1..9}) alias "$index"="cd +${index}"; unset index

#
# Plugins (antidote, see ~/.zsh_plugins.txt)
#

zstyle ':zephyr:plugin:completion' use-cache 'yes'   # reuse the dump for 20h, like prezto
zstyle ':zephyr:plugin:completion' immediate 'yes'   # run compinit now, not on first prompt
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=15'

# Regenerate the static plugin file only when ~/.zsh_plugins.txt changes.
# antidote itself is loaded lazily, so it costs nothing on a normal startup.
fpath=($DOTFILESDIR/modules/antidote/functions $fpath)
autoload -Uz antidote
zsh_plugins_txt="${ZDOTDIR:-$HOME}/.zsh_plugins.txt"
zsh_plugins_zsh="${DOTFILESDIR}/var/zsh-init-cache/zsh_plugins.zsh"
if [[ ! "$zsh_plugins_zsh" -nt "$zsh_plugins_txt" ]]; then
  (
    source "${DOTFILESDIR}/modules/antidote/antidote.zsh"
    antidote bundle <"$zsh_plugins_txt" >|"$zsh_plugins_zsh"
  )
fi
source "$zsh_plugins_zsh"
unset zsh_plugins_txt zsh_plugins_zsh

# history substring search on Up/Down, Ctrl+P/N (emacs) and k/j (vi)
bindkey -M emacs "^P" history-substring-search-up
bindkey -M emacs "^N" history-substring-search-down
bindkey -M vicmd "k" history-substring-search-up
bindkey -M vicmd "j" history-substring-search-down
# arrow keys come from terminfo, which is empty without a terminal (e.g. in CI)
for keymap in 'emacs' 'viins'; do
  [[ -n "$key_info[Up]" ]] && bindkey -M "$keymap" "$key_info[Up]" history-substring-search-up
  [[ -n "$key_info[Down]" ]] && bindkey -M "$keymap" "$key_info[Down]" history-substring-search-down
done
unset keymap

# prompt
if (( $+commands[starship] )); then
  zsh_cached_init starship "starship init zsh --print-full-init"
fi

# zoxide (replaces fasd): `j foo` jumps, `ji foo` picks interactively with fzf
if (( $+commands[zoxide] )); then
  zsh_cached_init zoxide "zoxide init zsh --cmd j"

  # fasd-style comma completion: `cd ,dot,mod<Tab>` offers zoxide's matching
  # directories, best first (zoxide tracks directories only, not files)
  function _zoxide_comma {
    [[ "$PREFIX" == ,* ]] || return 1
    local -a terms dirs
    local term pattern='(#i)*'
    terms=(${(s:,:)PREFIX})
    for term in $terms; pattern+="${(b)term}*"
    # like fasd, terms match anywhere in the path, in order
    dirs=(${(f)"$(zoxide query --list 2>/dev/null)"})
    dirs=(${(M)dirs:#${~pattern}})
    (( $#dirs )) || return 1
    compstate[insert]=menu
    compadd -U -V zoxide -- $dirs
  }
  zstyle -a ':completion:*' completer _zc
  zstyle ':completion:*' completer _zoxide_comma ${_zc:#_zoxide_comma}
  unset _zc
fi

# key mappings
bindkey "^[^[[C"  forward-word              # alt + right
bindkey "^[^[[D"  backward-word             # alt + left
bindkey "^[^[[A"  _history-complete-older   # alt + up
bindkey "^[^[[B"  _history-complete-newer   # alt + down

# Std aliases

alias ls="ls --color=auto"
alias -g L="|less"

#
# Paths
#

typeset -gU cdpath fpath mailpath path

# Set the list of directories that Zsh searches for programs.
path=(
  $DOTFILESDIR/bin
  $path
)

# gpg-agent
if (( $+commands[gpg-agent] )); then
  # export SSH_AUTH_SOCK every time to overwrite defauls on macOS
  if [[ "$OSTYPE" == darwin* ]]; then
    export SSH_AUTH_SOCK="${HOME}/.gnupg/S.gpg-agent.ssh"
    export GPG_TTY=$TTY
  fi

  if ! ps x -o pid,ucomm | grep -q -- 'gpg-agent'; then
    if [ ! -S "${HOME}/.gnupg/S.gpg-agent.ssh" ]; then
      local pinentry
      if (( $+commands[pinentry-mac] )); then
        gpg-agent --daemon --enable-ssh-support --pinentry-program $commands[pinentry-mac] >/dev/null
      else
        gpg-agent --daemon --enable-ssh-support >/dev/null
      fi

      export SSH_AUTH_SOCK="${HOME}/.gnupg/S.gpg-agent.ssh"
      export GPG_TTY=$TTY
    fi
  fi
fi

# modern apps

if (( $+commands[eza] )); then
  alias ll="eza -l"
  alias lla="eza -la"
fi

if (( $+commands[curlie] )); then
  alias curll=curlie
fi

if (( $+commands[procs] )); then
  alias pss=procs
fi

if (( $+commands[bat] )); then
  alias catt=bat
fi

if (( $+commands[dust] )); then
  alias duu=dust
fi

if (( $+commands[fd] )); then
  alias findd=fd
fi

if (( $+commands[gopass] )); then
  alias p="gopass show"
  alias pc="gopass show -c"
  alias pf="gopass show -f"
  alias pass=gopass
fi

if (( $+commands[git] )); then
  # formats formerly defined by prezto's git module
  _git_log_medium_format='%C(bold)Commit:%C(reset) %C(green)%H%C(red)%d%n%C(bold)Author:%C(reset) %C(cyan)%an <%ae>%n%C(bold)Date:%C(reset)   %C(blue)%ai (%ar)%C(reset)%n%+B'
  _git_status_ignore_submodules='none'

  # git
  alias g=git
  # fetch
  alias gf='git fetch'
  alias gfa='git fetch --all'
  alias gfm='git pull'
  # working copy
  alias gws='git status --ignore-submodules=$_git_status_ignore_submodules --short'
  alias gwd='git diff --no-ext-diff'
  alias gwdc='git diff --no-ext-diff --cached'
  alias gwds='git difftool --no-symlinks --dir-diff'
  alias gwdsc='git difftool --no-symlinks --dir-diff --cached'
  # log
  alias gl='git log --topo-order --pretty=format:"$_git_log_medium_format"'
  alias gll='git log --graph --pretty=format:"%C(yellow)%h%Cred%d %Creset%s%Cblue [%cn]" --decorate'
  alias gls='git log --topo-order --stat --pretty=format:"$_git_log_medium_format"'
  alias gld='git log --topo-order --stat --patch --full-diff --pretty=format:"$_git_log_medium_format"'
  # push
  alias gp='git push'
  alias gpc='git push --set-upstream origin "$(git branch --show-current 2> /dev/null)"'
  # commit
  alias gc='git commit --verbose'
  alias gcm='git commit --message'
  # branch
  alias gb='git branch'
  alias gbc='git checkout -b'
  # checkout
  alias gco='git checkout'
fi

# kitty special
if (( $+commands[kitty] )); then
  alias d="kitty +kitten diff"
  alias s="kitty +kitten ssh"
  alias icat="kitty +kitten icat"
fi

# direnv
if (( $+commands[direnv] )); then
  zsh_cached_init direnv "direnv hook zsh"
fi

# rbenv
if (( $+commands[rbenv] )); then
  zsh_cached_init rbenv "rbenv init - zsh"
fi

# granted
if (( $+commands[assume] )); then
  alias assume=". assume"
fi

# end profiling
if [[ -n $__zprof ]]; then
  zprof
fi

