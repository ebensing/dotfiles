# ~/.bashrc: executed by bash(1) for non-login shells.
# see /usr/share/doc/bash/examples/startup-files (in the package bash-doc)
# for examples
# source ~/.bash_git
# If not running interactively, don't do anything
[ -z "$PS1" ] && return

# don't put duplicate lines or lines starting with space in the history.
# See bash(1) for more options
HISTCONTROL=ignoreboth

# append to the history file, don't overwrite it
shopt -s histappend

# for setting history length see HISTSIZE and HISTFILESIZE in bash(1)
HISTSIZE=1000
HISTFILESIZE=2000

# check the window size after each command and, if necessary,
# update the values of LINES and COLUMNS.
shopt -s checkwinsize

# If set, the pattern "**" used in a pathname expansion context will
# match all files and zero or more directories and subdirectories.
#shopt -s globstar

# make less more friendly for non-text input files, see lesspipe(1)
[ -x /usr/bin/lesspipe ] && eval "$(SHELL=/bin/sh lesspipe)"

# set variable identifying the chroot you work in (used in the prompt below)
if [ -z "$debian_chroot" ] && [ -r /etc/debian_chroot ]; then
    debian_chroot=$(cat /etc/debian_chroot)
fi

# set a fancy prompt (non-color, unless we know we "want" color)
case "$TERM" in
    xterm-color) color_prompt=yes;;
esac

# uncomment for a colored prompt, if the terminal has the capability; turned
# off by default to not distract the user: the focus in a terminal window
# should be on the output of commands, not on the prompt
force_color_prompt=yes

if [ -n "$force_color_prompt" ]; then
    if [ -x /usr/bin/tput ] && tput setaf 1 >&/dev/null; then
	# We have color support; assume it's compliant with Ecma-48
	# (ISO/IEC-6429). (Lack of such support is extremely rare, and such
	# a case would tend to support setf rather than setaf.)
	color_prompt=yes
    else
	color_prompt=
    fi
fi

if [ "$color_prompt" = yes ]; then
    PS1='${debian_chroot:+($debian_chroot)}\[\033[00;34m\]\u\[\033[00m\]:\[\033[1;92m\]$(__git_ps1 "(%s)")\[\033[0m\] \[\033[01;34m\]\w\[\033[00m\]\$ '
else
    PS1='${debian_chroot:+($debian_chroot)}\u@\h:\w\$ '
fi
unset color_prompt force_color_prompt

# If this is an xterm set the title to user@host:dir
case "$TERM" in
xterm*|rxvt*)
    PS1="\[\e]0;${debian_chroot:+($debian_chroot)}\u@\h: \w\a\]$PS1"
    ;;
*)
    ;;
esac

# enable color support of ls and also add handy aliases
if [ -x /usr/bin/dircolors ]; then
    test -r ~/.dircolors && eval "$(dircolors -b ~/.dircolors)" || eval "$(dircolors -b)"
    alias ls='ls --color=auto'
    #alias dir='dir --color=auto'
    #alias vdir='vdir --color=auto'

    alias grep='grep -n --color=auto'
    alias fgrep='fgrep -n --color=auto'
    alias egrep='egrep -n --color=auto'
else
    # make grep show line numbers
    alias grep='grep -n'
fi

# some more ls aliases
alias ll='ls -alF'
alias la='ls -A'
alias l='ls -CF'

# Add an "alert" alias for long running commands.  Use like so:
#   sleep 10; alert
alias alert='notify-send --urgency=low -i "$([ $? = 0 ] && echo terminal || echo error)" "$(history|tail -n1|sed -e '\''s/^\s*[0-9]\+\s*//;s/[;&|]\s*alert$//'\'')"'

# Alias definitions.
# You may want to put all your additions into a separate file like
# ~/.bash_aliases, instead of adding them here directly.
# See /usr/share/doc/bash-doc/examples in the bash-doc package.

if [ -f ~/.bash_aliases ]; then
    . ~/.bash_aliases
fi

# enable programmable completion features (you don't need to enable
# this, if it's already enabled in /etc/bash.bashrc and /etc/profile
# sources /etc/bash.bashrc).
if [ -f /etc/bash_completion ] && ! shopt -oq posix; then
    . /etc/bash_completion
fi


aws=`which aws`
if [ $aws ]; then
  # command completion for awscli
  complete -C aws_completer aws
  # SSO login via device code: prints a URL to approve from any device, and
  # pushes the URL and code to the phone through a Home Assistant webhook if
  # ~/.config/awsl/ha-webhook-url exists (kept out of this repo).
  awsl() {
    local hook_file=~/.config/awsl/ha-webhook-url
    local hook=""
    [ -r "$hook_file" ] && hook=$(<"$hook_file")
    aws sso login --sso-session ebensing --use-device-code --no-browser "$@" 2>&1 |
    {
      local line code=""
      while IFS= read -r line; do
        printf '%s\n' "$line"
        [ -n "$hook" ] || continue
        if [[ $line =~ ^[A-Z0-9]{4}-[A-Z0-9]{4}$ ]]; then
          code=$line
        elif [[ -n $code && $line =~ ^https:// ]]; then
          # The URL printed after the code is the one that autofills it
          curl -fsS -m 10 -X POST -H 'Content-Type: application/json' \
            -d "$(printf '{"url":"%s","code":"%s","host":"%s"}' "$line" "$code" "$(hostname)")" \
            "$hook" >/dev/null || echo "awsl: Home Assistant push failed" >&2
          hook=""
        fi
      done
    }
    return "${PIPESTATUS[0]}"
  }
fi

export EDITOR=vim

alias gbu='git branch --set-upstream'

pullBranch() {
  git pull --rebase origin $1
}

alias p=pullBranch

# pretty git log
alias gl="git log --graph --pretty=format:'%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset' --abbrev-commit"

# generating ssh keys
doGenKeys() {
  ssh-keygen -t ed25519 -C $1
}
alias genkeys=doGenKeys

alias genpass="openssl rand -base64 32"

# fnm
FNM_PATH="/home/ebensing/.local/share/fnm"
if [ -d "$FNM_PATH" ]; then
  export PATH="$FNM_PATH:$PATH"
  eval "$(fnm env --use-on-cd --shell bash)"
fi

# pnpm (standalone install via get.pnpm.io). Must come after fnm so it
# shadows the Corepack pnpm shim that ships with each fnm Node version.
export PNPM_HOME="$HOME/.local/share/pnpm"
case ":$PATH:" in
  *":$PNPM_HOME/bin:"*) ;;
  *) export PATH="$PNPM_HOME/bin:$PATH" ;;
esac

export LHCI_CHROME_PATH=/usr/bin/google-chrome



[ -f "$HOME/.local/bin/env" ] && . "$HOME/.local/bin/env"

# This is default install for uv
export PATH="$HOME/.local/bin:$PATH"

export PATH="$PATH:/opt/mssql-tools18/bin"

export AWS_REGION="us-east-2"

alias gc='f(){
    remote="${1:-origin}"

    git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "not a repo"; return 1; }

    git fetch "$remote" --prune || { echo "fetch failed for remote: $remote"; return 1; }

    gone=$(git for-each-ref --format="%(refname:short) %(upstream:short) %(upstream:track)" refs/heads \
      | awk -v r="$remote" '\''$3=="[gone]" && $2 ~ "^"r"/" {print $1}'\'')

    [ -z "$gone" ] && { echo "no gone branches for remote: $remote"; return 0; }

    echo "$gone" | xargs -r git branch -D
  }; f'

# Secrets
if [ -f ~/.bash_secrets ]; then
    source ~/.bash_secrets
fi

alias cm='f(){
    local branch
    branch=$(git remote show origin 2>/dev/null | awk "/HEAD branch/ {print \$NF}")
    [ -z "$branch" ] && branch=$(git rev-parse --verify main &>/dev/null && echo main || echo master)
    git checkout "$branch"
    git pull --rebase origin "$branch"
}; f'

# Entire CLI shell completion
source <(entire completion bash)

# 1Password CLI shell completion
command -v op &>/dev/null && source <(op completion bash)

# Sign in to 1Password in this shell, unless already signed in
alias opin='op whoami &>/dev/null || eval "$(op signin)"'

export BROWSER=/usr/local/bin/edge-wsl
# Pick the Edge profile links open in, by display name or directory
# (`edge-wsl --list-profiles` shows both). Unset = Edge's last-used profile.
# export EDGE_PROFILE=Gravitate

# Claude Code keeps full mouse support inside herdr (clicking and selecting).
# Ctrl-clicking a link opens two tabs, because Windows Terminal opens the OSC 8
# hyperlink itself and Claude Code separately opens it via $BROWSER. Plain-click
# links instead: only Claude Code sees that, so exactly one tab opens.

alias cld="claude --allow-dangerously-skip-permissions"

# Pass stdin through to stdout, and open the first Tailscale login link seen
# in it in Edge profile $1. Used to auto-open Tailscale SSH's "additional check" link.
_open_tailscale_login() {
  local line opened=
  while IFS= read -r line || [[ -n $line ]]; do
    printf '%s\n' "$line"
    if [[ -z $opened && $line =~ (https://login\.tailscale\.com/[^[:space:]]+) ]]; then
      opened=1
      EDGE_PROFILE="$1" edge-wsl "${BASH_REMATCH[1]}" &>/dev/null &
    fi
  done
}

# SSH to rei-wsl over Tailscale, forwarding local ports 8000 and 8001 to rei-wsl's localhost.
# The sign-in link Tailscale SSH prints (on stderr) opens in the personal Edge profile.
unalias ssh-rei 2>/dev/null
ssh-rei() {
  tailscale ssh rei-wsl -L 8000:localhost:8000 -L 8001:localhost:8001 "$@" \
    2> >(_open_tailscale_login "Profile 2" >&2)
}

# Log in to finance-proxy in the "Profile 2" Edge profile (last-used profile if it's gone)
alias fpl='EDGE_PROFILE="Profile 2" finance-proxy login'

# Update CLI tools (sam, entire, claude)
updateTools() {
  if command -v sam &>/dev/null; then
    local sam_installed sam_latest
    sam_installed=$(sam --version 2>/dev/null | command grep -oE '[0-9]+\.[0-9]+\.[0-9]+')
    # releases/latest redirects to .../tag/vX.Y.Z; grab the version from the Location header
    sam_latest=$(curl -fsSLI -o /dev/null -w '%{url_effective}' https://github.com/aws/aws-sam-cli/releases/latest | command grep -oE '[0-9]+\.[0-9]+\.[0-9]+')
    if [[ -n "$sam_latest" && "$sam_installed" == "$sam_latest" ]]; then
      echo "sam is already up to date ($sam_installed)"
    else
      echo "Updating sam ($sam_installed -> ${sam_latest:-unknown})..."
      curl -Lo /tmp/aws-sam-cli.zip https://github.com/aws/aws-sam-cli/releases/latest/download/aws-sam-cli-linux-x86_64.zip
      unzip -o /tmp/aws-sam-cli.zip -d /tmp/sam-installation
      sudo /tmp/sam-installation/install --update
      rm -rf /tmp/aws-sam-cli.zip /tmp/sam-installation
    fi
  else
    echo "sam not installed, skipping"
  fi

  if command -v entire &>/dev/null; then
    echo "Updating entire..."
    curl -fsSL https://entire.io/install.sh | bash
  else
    echo "entire not installed, skipping"
  fi

  if command -v claude &>/dev/null; then
    echo "Updating claude..."
    claude update
  else
    echo "claude not installed, skipping"
  fi

  if command -v herdr &>/dev/null; then
    echo "Updating herdr..."
    herdr update
  else
    echo "herdr not installed, skipping"
  fi

}
alias update_tools=updateTools
alias uts=updateTools

alias fmp='aws sso login --sso-session fmp'
