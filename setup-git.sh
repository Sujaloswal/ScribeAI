#!/bin/bash

# ScribeAI Git Setup Script
# This script initializes Git and creates all branches

echo "🚀 ScribeAI Git Setup"
echo "===================="
echo ""

# Check if Git is installed
if ! command -v git &> /dev/null; then
    echo "❌ Git is not installed. Please install Git first."
    exit 1
fi

echo "✅ Git is installed"
echo ""

# Initialize Git repository
echo "📦 Initializing Git repository..."
git init

# Add all files
echo "📝 Adding files to Git..."
git add .

# Initial commit
echo "💾 Creating initial commit..."
git commit -m "Initial commit: ScribeAI mobile app with backend

Features:
- Flutter mobile app with real-time recording
- Node.js backend with Express and Socket.io
- Google Gemini AI integration for transcription
- Better Auth for authentication
- PostgreSQL database with Prisma ORM
- SOAP note generation for clinical documentation
- Real-time WebSocket communication
- Responsive UI with hamburger menu navigation"

# Rename to main branch
echo "🔄 Renaming branch to main..."
git branch -M main

echo ""
echo "✅ Git repository initialized!"
echo ""
echo "📋 Next steps:"
echo "1. Create a new repository on GitHub: https://github.com/new"
echo "2. Run these commands (replace YOUR_USERNAME):"
echo ""
echo "   git remote add origin https://github.com/YOUR_USERNAME/scribeai-mobile.git"
echo "   git push -u origin main"
echo ""
echo "3. Create additional branches:"
echo "   git checkout -b develop"
echo "   git push -u origin develop"
echo ""
echo "   git checkout -b feature/authentication"
echo "   git push -u origin feature/authentication"
echo ""
echo "   git checkout -b feature/recording"
echo "   git push -u origin feature/recording"
echo ""
echo "   git checkout -b feature/transcription"
echo "   git push -u origin feature/transcription"
echo ""
echo "   git checkout -b feature/soap-notes"
echo "   git push -u origin feature/soap-notes"
echo ""
echo "   git checkout -b feature/ui-improvements"
echo "   git push -u origin feature/ui-improvements"
echo ""
echo "📖 See GIT_SETUP.md for detailed instructions"
echo ""
