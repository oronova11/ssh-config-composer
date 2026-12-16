#!/usr/bin/env bash
# shellcheck shell=bash

COMPOSER_OUTPUT=""
COMPOSER_HEADER=""
COMPOSER_NAMES=()
COMPOSER_PATHS=()
COMPOSER_REQUIRED=()

composer_reset() {
  COMPOSER_OUTPUT=""
  COMPOSER_HEADER=""
  COMPOSER_NAMES=()
  COMPOSER_PATHS=()
  COMPOSER_REQUIRED=()
}

trim() {
  local value="$1"
  value="${value#"${value%%[![:space:]]*}"}"
  value="${value%"${value##*[![:space:]]}"}"
  printf '%s' "$value"
}

strip_quotes() {
  local value="$1"
  if [[ ${#value} -ge 2 && ${value:0:1} == '"' && ${value: -1} == '"' ]]; then
    value="${value:1:${#value}-2}"
  fi
  printf '%s' "$value"
}

parse_config() {
  local config_file="$1"
  local line key value section current=-1
  local i

  if [[ ! -f $config_file ]]; then
    printf 'config not found: %s\n' "$config_file" >&2
    return 2
  fi

  composer_reset
  section=""

  while IFS= read -r line || [[ -n $line ]]; do
    line=$(trim "$line")
    [[ -z $line ]] && continue
    [[ $line == \#* ]] && continue

    case "$line" in
      "[output]")
        section="output"
        continue
        ;;
      "[[fragment]]")
        section="fragment"
        current=${#COMPOSER_NAMES[@]}
        COMPOSER_NAMES+=("")
        COMPOSER_PATHS+=("")
        COMPOSER_REQUIRED+=("false")
        continue
        ;;
    esac

    if [[ $line != *=* ]]; then
      printf 'invalid config line: %s\n' "$line" >&2
      return 2
    fi

    key=$(trim "${line%%=*}")
    value=$(trim "${line#*=}")
    value=$(strip_quotes "$value")

    if [[ $section == "output" ]]; then
      case "$key" in
        path) COMPOSER_OUTPUT="$value" ;;
        header) COMPOSER_HEADER="$value" ;;
        *)
          printf 'unknown output key: %s\n' "$key" >&2
          return 2
          ;;
      esac
    elif [[ $section == "fragment" && $current -ge 0 ]]; then
      case "$key" in
        name) COMPOSER_NAMES[$current]="$value" ;;
        path) COMPOSER_PATHS[$current]="$value" ;;
        required)
          if [[ $value != "true" && $value != "false" ]]; then
            printf 'required must be true or false: %s\n' "$value" >&2
            return 2
          fi
          COMPOSER_REQUIRED[$current]="$value"
          ;;
        *)
          printf 'unknown fragment key: %s\n' "$key" >&2
          return 2
          ;;
      esac
    else
      printf 'key outside a section: %s\n' "$key" >&2
      return 2
    fi
  done < "$config_file"

  if [[ -z $COMPOSER_OUTPUT ]]; then
    printf 'missing output.path in %s\n' "$config_file" >&2
    return 2
  fi

  if [[ ${#COMPOSER_NAMES[@]} -eq 0 ]]; then
    printf 'no fragments declared in %s\n' "$config_file" >&2
    return 2
  fi

  for ((i = 0; i < ${#COMPOSER_NAMES[@]}; i++)); do
    if [[ -z ${COMPOSER_NAMES[$i]} || -z ${COMPOSER_PATHS[$i]} ]]; then
      printf 'fragment %d needs name and path\n' "$i" >&2
      return 2
    fi
  done
}

compose_config() {
  local root="$1"
  local output="$2"
  local check_mode="$3"
  local i name path missing=0

  if [[ $check_mode != "true" ]]; then
    mkdir -p "$(dirname "$output")"
    : > "$output"
    if [[ -n $COMPOSER_HEADER ]]; then
      printf '%s\n\n' "$COMPOSER_HEADER" >> "$output"
    fi
  fi

  for ((i = 0; i < ${#COMPOSER_NAMES[@]}; i++)); do
    name=${COMPOSER_NAMES[$i]}
    path="$root/${COMPOSER_PATHS[$i]}"

    if [[ ! -f $path ]]; then
      if [[ ${COMPOSER_REQUIRED[$i]} == "true" ]]; then
        printf 'missing required fragment: %s (%s)\n' "$name" "$path" >&2
        missing=1
      else
        printf 'skip optional fragment: %s\n' "$name" >&2
      fi
      continue
    fi

    if [[ $check_mode == "true" ]]; then
      printf 'ok: %s -> %s\n' "$name" "${COMPOSER_PATHS[$i]}"
    else
      {
        printf '# fragment: %s\n' "$name"
        cat "$path"
        printf '\n'
      } >> "$output"
    fi
  done

  if [[ $missing -ne 0 ]]; then
    return 1
  fi

  if [[ $check_mode == "true" ]]; then
    printf 'checked %d fragment(s)\n' "${#COMPOSER_NAMES[@]}"
  else
    printf 'wrote %s\n' "$output"
  fi
}
