#!/bin/bash
# This script creates the web.env file from Vercel's environment variables.

echo "Creating web.env file from Vercel secrets..."

# Use > for the first line to create/overwrite the file.
echo "FIREBASE_API_KEY_WEB=$FIREBASE_API_KEY_WEB" > web.env

# Use >> for subsequent lines to append to the file.
echo "FIREBASE_APP_ID_WEB=$FIREBASE_APP_ID_WEB" >> web.env
echo "FIREBASE_MESSAGING_SENDER_ID_WEB=$FIREBASE_MESSAGING_SENDER_ID_WEB" >> web.env
echo "FIREBASE_PROJECT_ID_WEB=$FIREBASE_PROJECT_ID_WEB" >> web.env
echo "FIREBASE_AUTH_DOMAIN_WEB=$FIREBASE_AUTH_DOMAIN_WEB" >> web.env
echo "FIREBASE_STORAGE_BUCKET_WEB=$FIREBASE_STORAGE_BUCKET_WEB" >> web.env
echo "FIREBASE_APP_ID_WINDOWS=$FIREBASE_APP_ID_WINDOWS" >> web.env

echo "web.env file created successfully."