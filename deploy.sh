#!/bin/bash
set -e
echo "📦 Building Svelte app..."
npm run build
echo "🚀 Deploying to Nginx..."
cp -r dist/* /var/www/index/
echo "✅ Done!"
