@echo off
setlocal EnableExtensions
cd /d "%~dp0"

set "REMOTE=origin"
set "BRANCH=main"

git rev-parse --is-inside-work-tree >nul 2>nul
if errorlevel 1 (
  echo This folder is not inside a Git repository.
  choice /C YN /M "Initialize a new Git repository in this project folder"
  if errorlevel 2 (
    echo Cancelled. No repository was initialized.
    exit /b 0
  )
  git init
  if errorlevel 1 (
    echo Failed to initialize the Git repository.
    exit /b 1
  )
  git branch -M "%BRANCH%"
  if errorlevel 1 (
    echo Failed to set the initial branch to "%BRANCH%".
    exit /b 1
  )
)

git remote get-url "%REMOTE%" >nul 2>nul
if not errorlevel 1 goto :REMOTE_READY
echo No "%REMOTE%" remote is configured.
set "REPOSITORY_URL="
set /p "REPOSITORY_URL=Enter the empty GitHub repository URL (HTTPS or SSH): "
if not defined REPOSITORY_URL (
  echo No repository URL entered. Nothing was changed.
  exit /b 1
)
git remote add "%REMOTE%" "%REPOSITORY_URL%"
if errorlevel 1 (
  echo Failed to add the "%REMOTE%" remote.
  exit /b 1
)
:REMOTE_READY

for /f "delims=" %%B in ('git branch --show-current 2^>nul') do set "CURRENT_BRANCH=%%B"
if not "%CURRENT_BRANCH%"=="%BRANCH%" (
  echo This script pushes "%BRANCH%", but the current branch is "%CURRENT_BRANCH%".
  echo Switch to "%BRANCH%" and run the script again.
  exit /b 1
)

echo.
echo Changes in this project:
git status --short --untracked-files=all
echo.
choice /C YN /M "Stage all project changes for a commit"
if errorlevel 2 (
  echo Cancelled. No files were staged or pushed.
  exit /b 0
)

git add -A
if errorlevel 1 (
  echo Failed to stage project changes.
  exit /b 1
)

git diff --cached --quiet
if not errorlevel 1 (
  echo No staged changes to commit.
  exit /b 0
)

echo.
echo Review the staged changes before continuing:
git status --short
git diff --cached --stat
echo.
choice /C YN /M "Commit the staged changes shown above"
if errorlevel 2 (
  echo Commit cancelled. Changes remain staged locally; nothing was pushed.
  exit /b 0
)

set /p "COMMIT_MESSAGE=Commit message: "
if not defined COMMIT_MESSAGE set "COMMIT_MESSAGE=Update CivicConnect project"

git commit -m "%COMMIT_MESSAGE%"
if errorlevel 1 (
  echo Commit failed. Review the Git output above.
  exit /b 1
)

echo.
choice /C YN /M "Push the new commit to %REMOTE%/%BRANCH%"
if errorlevel 2 (
  echo Commit kept locally; push was cancelled.
  exit /b 0
)

git credential-manager --version >nul 2>nul
if errorlevel 1 (
  echo Git Credential Manager was not found. Git will use its configured authentication.
  goto :PUSH_TO_REMOTE
)
for /f "delims=" %%R in ('git remote get-url "%REMOTE%"') do set "REMOTE_URL=%%R"
if /I not "%REMOTE_URL:~0,8%"=="https://" (
  echo This is not an HTTPS remote. Git will use the configured SSH or Git credentials.
  goto :PUSH_TO_REMOTE
)
echo.
echo GitHub accounts known to Git Credential Manager:
git credential-manager github list
choice /C YN /M "Sign in to or select a GitHub account in your browser before pushing"
if errorlevel 2 goto :PUSH_TO_REMOTE
set "GITHUB_USERNAME="
set /p "GITHUB_USERNAME=GitHub username to use (leave blank to choose in the browser): "
if not defined GITHUB_USERNAME goto :LOGIN_WITH_BROWSER
git credential-manager github login --browser --username "%GITHUB_USERNAME%" --force
goto :LOGIN_RESULT

:LOGIN_WITH_BROWSER
git credential-manager github login --browser --force

:LOGIN_RESULT
if errorlevel 1 (
  echo GitHub sign-in failed. The commit remains local; nothing was pushed.
  exit /b 1
)
if not defined GITHUB_USERNAME goto :PUSH_TO_REMOTE
git config credential.https://github.com.username "%GITHUB_USERNAME%"
if errorlevel 1 (
  echo Failed to configure the GitHub account for this repository.
  exit /b 1
)

:PUSH_TO_REMOTE
git push "%REMOTE%" "%BRANCH%"
if errorlevel 1 (
  echo Push failed. The commit remains local; review the Git output above.
  exit /b 1
)

echo Push completed successfully.
exit /b 0
