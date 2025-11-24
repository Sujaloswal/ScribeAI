# Git Setup & Deployment Guide

## Branch Strategy

We use a multi-branch strategy for organized development:

```
main (production-ready)
├── develop (integration branch)
├── feature/* (new features)
├── bugfix/* (bug fixes)
└── release/* (release preparation)
```

## Initial Setup

### 1. Initialize Git Repository

```bash
cd D:\Scribe
git init
git add .
git commit -m "Initial commit: ScribeAI mobile app with backend"
```

### 2. Create GitHub Repository

1. Go to https://github.com/new
2. Repository name: `scribeai-mobile`
3. Description: "AI-powered voice recording and transcription mobile app"
4. **DO NOT** initialize with README (we already have one)
5. Click "Create repository"

### 3. Connect to GitHub

```bash
# Add remote repository
git remote add origin https://github.com/YOUR_USERNAME/scribeai-mobile.git

# Verify remote
git remote -v
```

## Branch Setup

### Create Main Branches

```bash
# Ensure you're on main
git branch -M main

# Create and push main branch
git push -u origin main

# Create develop branch
git checkout -b develop
git push -u origin develop

# Create feature branches
git checkout -b feature/authentication
git push -u origin feature/authentication

git checkout develop
git checkout -b feature/recording
git push -u origin feature/recording

git checkout develop
git checkout -b feature/transcription
git push -u origin feature/transcription

git checkout develop
git checkout -b feature/soap-notes
git push -u origin feature/soap-notes

git checkout develop
git checkout -b feature/ui-improvements
git push -u origin feature/ui-improvements
```

## Branch Descriptions

### `main`
- **Purpose**: Production-ready code
- **Protection**: Require pull request reviews
- **Deployment**: Auto-deploy to production
- **Merge from**: `develop` only

### `develop`
- **Purpose**: Integration branch for features
- **Testing**: All features tested here
- **Merge from**: `feature/*`, `bugfix/*`
- **Merge to**: `main` (via release branch)

### `feature/authentication`
- Better Auth integration
- Sign up/Sign in screens
- Session management
- User authentication flow

### `feature/recording`
- Audio recording functionality
- Pause/Resume controls
- Recording state management
- Audio chunk processing

### `feature/transcription`
- Gemini API integration
- Real-time transcription
- WebSocket communication
- Transcript display

### `feature/soap-notes`
- SOAP note generation
- Clinical documentation
- File download functionality
- Share functionality

### `feature/ui-improvements`
- Hamburger menu navigation
- Responsive design
- UI/UX enhancements
- Theme and styling

## Workflow

### Working on a Feature

```bash
# Start from develop
git checkout develop
git pull origin develop

# Create feature branch
git checkout -b feature/your-feature-name

# Make changes and commit
git add .
git commit -m "feat: add your feature description"

# Push to GitHub
git push -u origin feature/your-feature-name

# Create Pull Request on GitHub
# develop ← feature/your-feature-name
```

### Merging Features

```bash
# Update develop
git checkout develop
git pull origin develop

# Merge feature (after PR approval)
git merge feature/your-feature-name

# Push updated develop
git push origin develop

# Delete feature branch (optional)
git branch -d feature/your-feature-name
git push origin --delete feature/your-feature-name
```

### Creating a Release

```bash
# Create release branch from develop
git checkout develop
git checkout -b release/v1.0.0

# Update version numbers, changelog
# Test thoroughly

# Merge to main
git checkout main
git merge release/v1.0.0
git tag -a v1.0.0 -m "Release version 1.0.0"
git push origin main --tags

# Merge back to develop
git checkout develop
git merge release/v1.0.0
git push origin develop

# Delete release branch
git branch -d release/v1.0.0
```

## Commit Message Convention

Follow conventional commits:

```
feat: add new feature
fix: bug fix
docs: documentation changes
style: formatting, missing semicolons, etc.
refactor: code restructuring
test: adding tests
chore: maintenance tasks
```

Examples:
```bash
git commit -m "feat: add SOAP note generation"
git commit -m "fix: resolve authentication timeout issue"
git commit -m "docs: update README with setup instructions"
git commit -m "refactor: optimize audio chunk processing"
```

## Quick Commands

### Push All Branches

```bash
# Push all branches to GitHub
git push --all origin

# Push all tags
git push --tags origin
```

### View Branch Structure

```bash
# List all branches
git branch -a

# View branch graph
git log --oneline --graph --all --decorate
```

### Switch Branches

```bash
# Switch to existing branch
git checkout branch-name

# Create and switch to new branch
git checkout -b new-branch-name
```

## GitHub Repository Settings

### Branch Protection Rules (Recommended)

For `main` branch:
- ✅ Require pull request reviews before merging
- ✅ Require status checks to pass
- ✅ Require branches to be up to date
- ✅ Include administrators

For `develop` branch:
- ✅ Require pull request reviews
- ✅ Require status checks to pass

### Secrets Configuration

Add these secrets in GitHub Settings → Secrets:
- `DATABASE_URL` - PostgreSQL connection string
- `GEMINI_API_KEY` - Google Gemini API key
- `BETTER_AUTH_SECRET` - Authentication secret

## Deployment

### Manual Deployment

```bash
# Pull latest main
git checkout main
git pull origin main

# Build backend
cd scribeai_mobile/backend
npm install
npm run setup
npm start

# Build mobile app
cd ../
flutter build apk --release
```

### Automated Deployment (GitHub Actions)

See `.github/workflows/` for CI/CD pipelines:
- `backend-deploy.yml` - Backend deployment
- `mobile-build.yml` - Mobile app build
- `tests.yml` - Automated testing

## Troubleshooting

### Merge Conflicts

```bash
# Pull latest changes
git pull origin develop

# Resolve conflicts in files
# Edit conflicted files manually

# Mark as resolved
git add .
git commit -m "fix: resolve merge conflicts"
git push
```

### Reset to Remote

```bash
# Discard local changes
git fetch origin
git reset --hard origin/main
```

### Undo Last Commit

```bash
# Keep changes
git reset --soft HEAD~1

# Discard changes
git reset --hard HEAD~1
```

## Best Practices

1. ✅ **Commit Often** - Small, focused commits
2. ✅ **Pull Before Push** - Always sync before pushing
3. ✅ **Write Clear Messages** - Descriptive commit messages
4. ✅ **Test Before Merge** - Ensure code works
5. ✅ **Review Code** - Use pull requests
6. ✅ **Keep Branches Updated** - Regularly merge develop
7. ✅ **Delete Merged Branches** - Keep repository clean
8. ✅ **Tag Releases** - Version your releases
9. ✅ **Document Changes** - Update CHANGELOG.md
10. ✅ **Protect Secrets** - Never commit .env files

## Repository Structure

```
scribeai-mobile/
├── .github/
│   └── workflows/          # CI/CD pipelines
├── scribeai_mobile/
│   ├── backend/           # Node.js backend
│   ├── lib/               # Flutter app code
│   ├── android/           # Android config
│   └── ios/               # iOS config
├── .gitignore
├── README.md
├── GITHUB_DEPLOYMENT.md
├── GIT_SETUP.md
└── LICENSE
```

## Next Steps

1. ✅ Initialize Git repository
2. ✅ Create GitHub repository
3. ✅ Push main branch
4. ✅ Create and push develop branch
5. ✅ Create feature branches
6. ✅ Set up branch protection
7. ✅ Configure GitHub secrets
8. ✅ Set up CI/CD (optional)
9. ✅ Invite collaborators
10. ✅ Start development workflow

---

**Ready to push to GitHub!** 🚀
