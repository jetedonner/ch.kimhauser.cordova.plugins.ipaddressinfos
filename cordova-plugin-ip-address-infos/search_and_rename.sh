#!/bin/zsh

# ============================================================
# CONFIGURATION
# ============================================================

#  'com/example/ipaddress'
OLD='com/example/ipaddress'
NEW='ch/kimhauser/cordova/plugins/ipaddressinfos'

EXCLUDE_DIRS=(
    '.git'
    'node_modules'
    'platforms'
)

# ============================================================
# ARGUMENT HANDLING
# ============================================================

REPLACE=false
RMPLUGIN=false

# Collect positional arguments
ARGS=()

for arg in "$@"; do
    case "$arg" in
        "--replace"|"-r")
            REPLACE=true
            ;;
        "-  -plugin-rm"|"-p")
            RMPLUGIN=true
            ;;
        -*)
            echo "Unknown option: $arg"
            echo "Usage: $0 [OLD [NEW]] [--plugin-rm|-p] [--replace|-r]"
            exit 1
            ;;
        *)
            ARGS+=("$arg")
            ;;
    esac
done

# Validate argument count
if (( ${#ARGS[@]} > 3 )); then
    echo "Error: Too many arguments."
    echo "Usage: $0 [OLD [NEW]] [--plugin-rm|-p] [--replace|-r]"
    exit 1
fi

# Handle positional arguments
case ${#ARGS[@]} in

    0)
        # No arguments: use hardcoded defaults
        ;;

    1)
        # Only OLD provided: search-only mode
        OLD="${ARGS[1]}"
        REPLACE=false
        ;;

    2)
        # Both OLD and NEW provided
        OLD="${ARGS[1]}"
        NEW="${ARGS[2]}"
        ;;

esac

# Prevent empty search strings
if [[ -z "$OLD" ]]; then
    echo "Error: OLD cannot be empty."
    exit 1
fi

# ============================================================
# INITIALIZATION
# ============================================================

if [[ "$RMPLUGIN" == true ]]; then
    ./clean-from-plugin.sh
    echo "=> Removed Plugin!"
fi

SCRIPT_PATH="${0:A}"

EXCLUDES=()
for dir in "${EXCLUDE_DIRS[@]}"; do
    EXCLUDES+=(-type d -name "$dir" -prune -o)
done

echo "========================================"
echo "SEARCH AND REPLACE"
echo "========================================"
echo "Search:  $OLD"
echo "Replace: $NEW"
# echo "Mode:    $([[ "$REPLACE" == true ]] && echo 'REPLACE' || echo 'PREVIEW')"
if (( ${#ARGS[@]} == 1 )); then
    echo "Mode: SEARCH ONLY"
else
    echo "Mode: $([[ "$REPLACE" == true ]] && echo 'REPLACE' || echo 'PREVIEW')"
fi
echo "========================================"

# ============================================================
# 1. PREVIEW MATCHES IN FILE CONTENTS
# ============================================================

echo
echo "=== MATCHES IN FILE CONTENTS ==="

find . "${EXCLUDES[@]}" -type f -print0 |
while IFS= read -r -d '' matched_file; do

    # Skip this script
    [[ "${matched_file:A}" == "$SCRIPT_PATH" ]] && continue

    if grep -IqF -- "$OLD" "$matched_file"; then
        echo
        echo "File: $matched_file"

        # Display matching lines with line numbers
        grep -nF -- "$OLD" "$matched_file"
    fi

done

# ============================================================
# 2. PREVIEW MATCHING FILE AND DIRECTORY NAMES
# ============================================================

echo
echo "=== MATCHING FILE AND DIRECTORY NAMES ==="

find . "${EXCLUDES[@]}" -name "*${OLD}*" -print0 |
while IFS= read -r -d '' matched_path; do

    # Skip this script
    [[ "${matched_path:A}" == "$SCRIPT_PATH" ]] && continue

    if [[ -d "$matched_path" ]]; then
        echo "Directory: $matched_path"
    else
        echo "File:      $matched_path"
    fi

done

# ============================================================
# 3. STOP HERE IN PREVIEW MODE
# ============================================================

# if [[ "$REPLACE" == false ]]; then
#     echo
#     echo "Preview complete. No changes made."
#     exit 0
# fi

if [[ "$REPLACE" == false ]]; then
    echo
    if (( ${#ARGS[@]} == 1 )); then
        echo "Search complete. No changes made."
    else
        echo "Preview complete. No changes made."
    fi
    exit 0
fi

# ============================================================
# 4. CONFIRM REPLACEMENT
# ============================================================

echo
echo "========================================"
echo "WARNING: Files and directories will be modified!"
echo "========================================"

printf "Do you really want to replace? (y/N) "
read -r CONFIRM

if [[ "$CONFIRM" != "y" ]]; then
    echo "Replacement cancelled. No changes made."
    exit 0
fi

# ============================================================
# 5. REPLACE OCCURRENCES INSIDE FILE CONTENTS
# ============================================================

echo
echo "=== REPLACING FILE CONTENTS ==="

find . "${EXCLUDES[@]}" -type f -print0 |
while IFS= read -r -d '' matched_file; do

    # Skip this script
    [[ "${matched_file:A}" == "$SCRIPT_PATH" ]] && continue

    if grep -IqF -- "$OLD" "$matched_file"; then

        OLD="$OLD" NEW="$NEW" perl -pi -e '
            BEGIN {
                $old = $ENV{"OLD"};
                $new = $ENV{"NEW"};
            }
            s/\Q$old\E/$new/g;
        ' -- "$matched_file"

        echo "Updated: $matched_file"
    fi

done

# ============================================================
# 6. RENAME FILES AND DIRECTORIES
# ============================================================

echo
echo "=== RENAMING FILES AND DIRECTORIES ==="

MATCHED_PATHS=()

while IFS= read -r -d '' matched_path; do

    # Skip this script
    [[ "${matched_path:A}" == "$SCRIPT_PATH" ]] && continue

    MATCHED_PATHS+=("$matched_path")

done < <(
    find . "${EXCLUDES[@]}" -name "*${OLD}*" -print0
)

# Sort paths by depth (deepest first)
MATCHED_PATHS=("${(@On)MATCHED_PATHS}")

for matched_path in "${MATCHED_PATHS[@]}"; do

    # Skip paths that no longer exist
    [[ -e "$matched_path" || -L "$matched_path" ]] || continue

    parent="${matched_path:h}"
    name="${matched_path:t}"
    newname="${name//$OLD/$NEW}"

    mv -- "$matched_path" "$parent/$newname"

    echo "Renamed: $matched_path -> $parent/$newname"

done

echo
echo "========================================"
echo "REPLACEMENT COMPLETE"
echo "========================================"