# GitHub Deployment Guide - ScribeAI

## Yes, You Can Push to Multiple Branches! ✅

This project can be organized with multiple branches for better workflow management.

## Recommended Branch Structure

```
main (or master)          → Production-ready code
├── develop               → Development/integration branch
├── feature/auth          → Authentication features
├── feature/recording     → Recording functionality
├── feature/transcription → AI transcription features
├── feature/ui-polish     → UI improvements
└── hotfix/bug-fixes      → Quick bug fixes
```

## Quick Setup Commands

### 1. Initialize Git (if not already done)
```bash
cd D:\Scribe
git init
```

### 2. Create .gitignore
```bash
# Already exists in scribeai_mobile/.gitignore
# Make sure to exclude:
# - .env files (contains API keys!)
# - node_modules/
# - build/
# - .dart_tool/
```

### 3. Create Main Branch
```bash
git add .
git commit -m "Initial commit: ScribeAI mobile app with backend"
git branch -M main
```

### 4. Add Remote Repository
```bash
git remote add origin https://github.com/YOUR_USERNAME/scribeai.git
```

### 5. Push to Main
```bash
git push -u origin main
```

## Creating and Pushing Multiple Branches

### Create Development Branch
```bash
git checkout -b develop
git push -u origin develop
```

### Create Feature Branches
```bash
# For new features
git checkout -b feature/recording-history
git add .
git commit -m "Add recording history screen"
git push -u origin feature/recording-history

# For UI improvements
git checkout -b feature/ui-enhancements
git add .
git commit -m "Improve UI with gradients and animations"
git push -u origin feature/ui-enhancements

# For backend improvements
git checkout -b feature/gemini-optimization
git add .
git commit -m "Optimize Gemini API with retry logic"
git push -u origin feature/gemini-optimization
```

### Switch Between Branches
```bash
git checkout main           # Switch to main
git checkout develop        # Switch to develop
git checkout feature/auth   # Switch to feature branch
```

### Merge Branches
```bash
# Merge feature into develop
git checkout develop
git merge feature/recording-history

# Merge develop into main (for release)
git checkout main
git merge develop
git push origin main
```

## Important: Protect Sensitive Data

### Before First Push - Update .gitignore
```bash
# Add to .gitignore if not already there:
scribeai_mobile/backend/.env
scribeai_mobile/backend/node_modules/
scribeai_mobile/build/
scribeai_mobile/.dart_tool/
*.log
.DS_Store
```

### Remove .env from Git (if accidentally committed)
```bash
git rm --cached scribeai_mobile/backend/.env
git commit -m "Remove .env from tracking"
```

## Recommended Workflow

### 1. Daily Development
```bash
git checkout develop
git pull origin develop
# Make changes
git add .
git commit -m "Description of changes"
git push origin develop
```

### 2. New Feature
```bash
git checkout develop
git checkout -b feature/new-feature-name
# Work on feature
git add .
git commit -m "Implement new feature"
git push -u origin feature/new-feature-name
# Create Pull Request on GitHub
```

### 3. Bug Fix
```bash
git checkout main
git checkout -b hotfix/fix-description
# Fix the bug
git add .
git commit -m "Fix: description"
git push -u origin hotfix/fix-description
# Merge to main and develop
```

## GitHub Repository Setup

### 1. Create Repository on GitHub
- Go to https://github.com/new
- Name: `scribeai` or `scribeai-mobile`
- Description: "AI-powered voice recording and transcription app"
- Choose: Public or Private
- Don't initialize with README (you already have one)

### 2. Push All Branches
```bash
# Push main
git push -u origin main

# Push develop
git checkout -b develop
git push -u origin develop

# Push all feature branches
git push --all origin
```

### 3. Set Default Branch
- On GitHub: Settings → Branches → Default branch → Choose `develop`

## Branch Protection Rules (Optional)

On GitHub, you can protect branches:
- Settings → Branches → Add rule
- Branch name pattern: `main`
- ✅ Require pull request reviews before merging
- ✅ Require status checks to pass
- ✅ Require branches to be up to date

## Useful Git Commands

```bash
# View all branches
git branch -a

# Delete local branch
git branch -d feature/old-feature

# Delete remote branch
git push origin --delete feature/old-feature

# View commit history
git log --oneline --graph --all

# Undo last commit (keep changes)
git reset --soft HEAD~1

# Discard all local changes
git reset --hard HEAD

# Pull latest from remote
git pull origin main

# View current branch
git branch --show-current
```

## Project Structure for GitHub

```
scribeai/
├── scribeai_mobile/          # Flutter mobile app
│   ├── lib/                  # Dart source code
│   ├── android/              # Android config
│   ├── ios/                  # iOS config
│   └── backend/              # Node.js backend
│       ├── src/              # TypeScript source
│       ├── server/           # Server entry point
│       └── prisma/           # Database schema
├── .gitignore
├── README.md
└── GITHUB_DEPLOYMENT.md      # This file
```

## Example README.md for GitHub

```markdown
# ScribeAI - Voice Recording & AI Transcription

AI-powered mobile app for recording, transcribing, and summarizing voice recordings.

## Features
- 🎙️ Real-time voice recording
- 🤖 AI-powered transcription (Gemini)
- 📝 Automatic summarization
- 📊 Recording history
- ⏸️ Pause/Resume support

## Tech Stack
- **Frontend**: Flutter (Dart)
- **Backend**: Node.js + Express + Socket.io
- **Database**: PostgreSQL (Supabase)
- **AI**: Google Gemini API
- **Auth**: Better Auth

## Setup
See [SETUP.md](SETUP.md) for installation instructions.

## Branches
- `main` - Production
- `develop` - Development
- `feature/*` - Feature branches
```

## Summary

✅ **Yes, you can push to multiple branches**
✅ **Recommended structure**: main → develop → feature branches
✅ **Always protect sensitive data** (.env files)
✅ **Use Pull Requests** for code review
✅ **Keep main branch stable** for production

Your project is ready to be pushed to GitHub with proper branch management!
