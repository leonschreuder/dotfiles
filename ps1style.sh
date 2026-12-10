#!/usr/bin/env bash
#
# Custom styling of the ps1 line
#======================================================================
# https://wiki.archlinux.org/index.php/Bash/Prompt_customization

# BLACK="\[\e[30m\]"
# RED="\[\e[31m\]"
# GREEN="\[\e[32m\]"
# YELLOW="\[\e[33m\]"
BLUE="\[\e[34m\]"
PINK="\[\e[35m\]"
CYAN="\[\e[36m\]"
WHITE="\[\e[37m\]"
NO_COLLOR="\[\e[0m\]"
BOLD="\[\e[1m\]"

# character repeated to indicate nesting depth
PRE_CHAR='❱'
if [ -z "$PREFIX_COLOR" ];then
  # Can set color in .lprofile. Defaults to this
  PREFIX_COLOR=$BLUE
fi

# shell state
#--------------------------------------------------------------------------------

# Indicator for how many environment layers we are currently in (local shell,
# ssh, tmux, shpool, sudo, ...). Built directly instead of counting first.
getNestingDepthIndicator() {
  local result="$PRE_CHAR"

  # remote shell (set by sshd)
  if [[ -n "$SSH_CONNECTION$SSH_CLIENT$SSH_TTY" ]]; then
    result=$result$PRE_CHAR
  fi

  # terminal multiplexers / session persistence
  [[ -n "$TMUX" ]] && result=$result$PRE_CHAR
  [[ -n "$STY" ]] && result=$result$PRE_CHAR
  if [[ -n "$SHPOOL_SESSION_NAME" || -n "$SHPOOL_SESSION_DIR" ]]; then
    result=$result$PRE_CHAR
  fi

  # privilege escalation
  [[ -n "$SUDO_USER" ]] && result=$result$PRE_CHAR

  echo "$result"
}

intToSubScript() {
  echo -e "\\u208$1"
}

intToSuperScript() {
  # Unicode is an inconsistent mess, also cross platform sucks for superscript,
  # so I've just hard-coded the chars and hope git or the browser will take
  # care of the encoding for me.
  case $1 in
    "1") echo '¹' ;;
    "2") echo '²' ;;
    "3") echo '³' ;;
    "4") echo '⁴' ;;
    "5") echo '⁵' ;;
    "6") echo '⁶' ;;
    "7") echo '⁷' ;;
    "8") echo '⁸'
  esac
  echo
}

# Job state
#--------------------------------------------------------------------------------

getPrettyJobCount() {
  jobCount=$( getJobCount )
  if [ $jobCount -gt 0 ]; then
    echo "$(intToSuperScript $jobCount)"
  else
    echo ''
  fi
}

getJobCount() {
  # Count jobs with shell builtins only (no wc/xargs subprocesses).
  set -- $( jobs -p )
  echo $#
}

# GIT state
#--------------------------------------------------------------------------------

# prints '(*master)' when on master. The '*' is added when there are local changes
getPrettyGitState() {
  gitBranch=$(git rev-parse --abbrev-ref HEAD 2> /dev/null)
  if [[ "$gitBranch" == "" ]]; then
    echo "∙"
  else
    echo "$(getGitStatusIndicator)$gitBranch"
  fi
}

getGitBranch() {
  gitBranch=$(git rev-parse --abbrev-ref HEAD 2> /dev/null)
  if [[ "$gitBranch" == "" ]]; then
    echo "∙"
  else
    echo "$gitBranch"
  fi
}

getGitStatusIndicator() {
  status="$(git status --porcelain 2>/dev/null)"
  [[ "$status" == "" ]] && return
  #  -  everything in index
  #  +  local changes on known files
  #  *  repo has unstaged files

  hasStaged="false"
  hasUnstaged="false"
  hasUntracked="false"
  while IFS=$'\n' read -r line; do
    if [[ "$line" =~ ^[A-Z] ]]; then  # has staged changes
      hasStaged="true"
    fi
    if [[ "$line" =~ ^.[A-Z] ]]; then  # current change is unstaged, or has unstaged parts
      hasUnstaged="true"
    fi
    if [[ "$line" =~ ^\? ]]; then  # has untracked files
      hasUntracked="true"
    fi
  done <<< "$status"
  indicator=""
  [[ "$hasStaged" == "true" ]] && indicator+="+"
  [[ "$hasUnstaged" == "true" ]] && indicator+="-"
  [[ "$hasUntracked" == "true" ]] && indicator+="?"


  echo -n "$indicator"
}


# `man bash` -> PROMPTING
# methods need escaping to not interfere with special charactes


lineStartIcon1="╭"
lineStartIcon2="╰"
timeIcon="꒾"
pathIcon="►"
gitIcon=""
venvIcon="▣"
shpoolIcon="◕"
# 𝌆 ◯  ¶ ◴ 🮟🮜 ◣◤ ◺◸ ┏ ╓ ╭╰
# ☈ ☐ ☗ ☢ ☡ ☷♻ ⚟ ⛛ ⛟  ⛭ ⛶ ⛙ ▣

time="$PREFIX_COLOR$timeIcon$NO_COLLOR\t" # \t adds time with seconds
path="$PREFIX_COLOR$pathIcon$NO_COLLOR \w" # \w adds current working dir
git="$PREFIX_COLOR$gitIcon$NO_COLLOR \$(getGitBranch) \$(getGitStatusIndicator)"

nestingIndicator="$PREFIX_COLOR\$(getNestingDepthIndicator)$NO_COLLOR"
jobCount="$WHITE\$(getPrettyJobCount)$NO_COLLOR"

prefixLine1="$PREFIX_COLOR$lineStartIcon1$NO_COLLOR"
prefixLine2="$PREFIX_COLOR$lineStartIcon2$NO_COLLOR"

# The prompt is stored as two halves around the dynamic "extras" (venv, shpool),
# which are inserted at the end of line 1 by _rebuild_ps1.
if [ -n "$SIMPLE_PS1" ]; then
  _PS1_LINE1="$prefixLine1 $time   $path"
  _PS1_LINE2=$'\n'"$prefixLine2 $PREFIX_COLOR$PRE_CHAR$NO_COLLOR $ "
else
  _PS1_LINE1="$prefixLine1 $time   $path   $git"
  _PS1_LINE2=$'\n'"$prefixLine2 $nestingIndicator $jobCount$ "
fi

# Rebuilds PS1 before every prompt. Anything that prepends to PS1 (python venv
# activate, conda, ...) is overwritten, so the prompt layout never breaks.
_rebuild_ps1() {
  local rc=$?
  local extra="" venv

  # python venv: VIRTUAL_ENV_PROMPT is the plain env name
  if [[ -n "$VIRTUAL_ENV_PROMPT" ]]; then
    venv=$VIRTUAL_ENV_PROMPT
  elif [[ -n "$VIRTUAL_ENV" ]]; then
    venv=${VIRTUAL_ENV##*/}  # older venvs don't set VIRTUAL_ENV_PROMPT
  fi
  [[ -n "$venv" ]] && extra+="   $PREFIX_COLOR$venvIcon$NO_COLLOR $BOLD$venv$NO_COLLOR"

  # shpool session
  if [[ -n "$SHPOOL_SESSION_NAME" ]]; then
    extra+="   $PREFIX_COLOR$shpoolIcon$NO_COLLOR $BOLD$SHPOOL_SESSION_NAME$NO_COLLOR"
  fi

  PS1="$_PS1_LINE1$extra$_PS1_LINE2"
  return $rc
}

# Register once (guard against re-sourcing); append so other hooks survive.
if [[ "$(declare -p PROMPT_COMMAND 2>/dev/null)" == "declare -a"* ]]; then
  [[ " ${PROMPT_COMMAND[*]} " != *" _rebuild_ps1 "* ]] && PROMPT_COMMAND=(_rebuild_ps1 "${PROMPT_COMMAND[@]}")
else
  [[ "$PROMPT_COMMAND" != *_rebuild_ps1* ]] && PROMPT_COMMAND="_rebuild_ps1${PROMPT_COMMAND:+; $PROMPT_COMMAND}"
fi

_rebuild_ps1
export PS1
