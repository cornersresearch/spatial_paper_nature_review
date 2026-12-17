import json
import os
import subprocess

import pandas as pd

RATIO_THRESHOLD = 25


def run_cloc(path):
    try:
        # Run cloc and capture output
        result = subprocess.run(['cloc', '--vcs=git', '--exclude-dir=.github,renv,venv', '--exclude-lang=Markdown', '--by-percent=cm', '--json', path],
                                capture_output=True, text=True, check=True)
        return json.loads(result.stdout)
    except subprocess.CalledProcessError as e:
        print(f"Error running cloc: {e}")
        return None
    except json.JSONDecodeError as e:
        print(f"Error decoding JSON from cloc output: {e}")
        return None


print('Scanning ' + os.getcwd())
# get results for entire repo
directory_results = run_cloc('.')
print("directory_results", directory_results)
# get list of files to get results for each file
file_list = subprocess.run('git ls-files', shell=True, check=True, capture_output=True).stdout.decode('utf-8').split(
    '\n')

# print("file_list", file_list)

print('\n~~~~~Individual Results~~~~~')
file_below_thresh = False

for individ_path in file_list:
    # print("INDIVID PATH", individ_path)
    if individ_path != '':
        results = run_cloc(individ_path)
        # print("results", results)
        
        # Check if results is a dictionary and has 'SUM' key
        if results and isinstance(results, dict) and 'SUM' in results:
            ratio_result = results['SUM']['comment']
            if ratio_result < RATIO_THRESHOLD:
                if not file_below_thresh:
                    print('Files with a comment to code ratio below the threshold:')
                file_below_thresh = True
                # print(f"{individ_path}: {ratio_result}%")
        else:
            print(f"No results for {individ_path} or 'SUM' key is missing.")

if not file_below_thresh:
    print('All files have acceptable comment to code ratios.')
    file_below_thresh = True
# print tab to emphasize specific results, f-strings don't support tabs
print('\t', end='')
print(f'{individ_path}: {str(round(ratio_result, 1)) + "%"}')

# print some positive encouragement when all files are above the comment threshold
if not file_below_thresh:
    print('All files are above the comment to code ratio threshold')
    print('You get a gold star! ⭐')

# convert results to a DataFrame for easier wrangling
results_df = pd.DataFrame(directory_results)
# drop overall stats and make row labels into a column
cleaned_results = results_df[results_df['header'].isna()].drop(columns='header').rename_axis(
    'new_head').reset_index()
# for some reason cloc outputs the SUM results with headers not ending in '_pct'
# so to make the table look better we'll remove '_pct' from other row labels
cleaned_results['new_head'] = cleaned_results['new_head'].str.replace('_pct', '').str.replace('nFiles',
                                                                                              'n_files').str.replace(
    'code', 'n_code_lines')
# convert the raw float values to pretty formatted percent strings
pivot_results = cleaned_results.pivot_table(columns='new_head').applymap(lambda x: round(x, 1))
pivot_results[['blank', 'comment']] = pivot_results[['blank', 'comment']].astype(str).apply(lambda x: x + '%')
pivot_results[['n_code_lines', 'n_files']] = pivot_results[['n_code_lines', 'n_files']].apply(
    lambda x: round(x, 0)).astype(str)

print('\n~~~~~~Overall Results~~~~~~')
print("All percents are out of the total number of code lines + comment lines")
# requires tabulate, output in a pretty markdown-style table
print(pivot_results.to_markdown(tablefmt="grid"))

# total comment ratio for entire directory is used to determine if test should fail
if directory_results['SUM']['comment'] < RATIO_THRESHOLD:
    print("Please go back and add more comments to your code")
print(0)
