# .github/check_files.sh
#!/bin/bash

# echo "$CI_COMMIT_BEFORE_SHA"
# echo "$CI_COMMIT_SHA"

# List the changed files (new or removed)
FILES_CHANGED=`git diff --name-status $CI_COMMIT_BEFORE_SHA $CI_COMMIT_SHA`

# Filter only added or deleted files
ADDED_FILES=$(echo "$FILES_CHANGED" | grep -E '^A' | awk '{print $2}')
DELETED_FILES=$(echo "$FILES_CHANGED" | grep -E '^D' | awk '{print $2}')
MODIFIED_FILES=$(echo "$FILES_CHANGED" | grep -E '^M' | awk '{print $2}')

# # Print the list of changed files
# echo "Changed files:"
# echo "$FILES_CHANGED"

# Check if there are added or deleted files
if [ -n "$ADDED_FILES" ] || [ -n "$DELETED_FILES" ]; then 
    # echo "Files have been added or removed"
    
    # Check if README.md is modified
    if [ -n "$MODIFIED_FILES" ] && [[ "$MODIFIED_FILES" == *"README.md"* ]]; then
        echo "README.md has been updated."
    else
        echo "Files have been added or removed. Please update README.md table of contents"
        exit 1
    fi
else
    echo "No files have been added or removed, no need to update README table of contents."
fi