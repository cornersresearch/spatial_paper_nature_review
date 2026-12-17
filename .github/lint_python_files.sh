#!/bin/bash

python_scripts=$(find . -type f -name "*.py" | grep -v 'venv' | grep -v '/\.' )
jupyter_notebooks=$(find . -type f -name "*.ipynb" | grep -v 'venv' | grep -v '^\.' )
issues=''

# check if variable is not empty
if [ -n "$python_scripts" ]
then
  echo "Linting python scripts:"
  for py_sc in $python_scripts
  do
    echo "======================="
    echo $"Linting file:"

    # remove header text from results
    cur_iss=$(pylint $py_sc | egrep -v '\*\*\*\*\*\*\*\*\*\*\*\*\* Module .*$') 

    # check if variable is not empty
    if [ -n "$cur_iss" ]
    then
      # newline needed for proper formatting
      issues="$py_sc"$'\n'$'\n'"$cur_iss"
      echo "$issues"
      echo "======================="
    fi
  done
else
  echo "No python scripts found"
fi

# check if variable is not empty
if [ -n "$jupyter_notebooks" ]
then
  echo "Linting jupyter notebooks"
  for jup_nb in $jupyter_notebooks
  do
    echo "======================="
    echo $"Linting notebook:"
    
    # remove header text from results
    cur_iss=$(nbqa pylint $jup_nb | egrep -v '\*\*\*\*\*\*\*\*\*\*\*\*\* Module .*$')

    # check if variable is not empty
    if [ -n "$cur_iss" ]
    then
      # newline needed for proper formatting
      issues="$jup_nb"$'\n'$'\n'"$cur_iss"
      echo "======================="
    fi
  done
else
  echo "No jupyter notebooks found"
fi
