#!/bin/sh
# Fail if a file in the current folder holds an email address, a phone number or a home folder path.
# The secret scanner does not look for these. Use @example.com for made-up addresses.
email='[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}'
phone='\+[0-9]{1,3}[ -]?[0-9]{5}[ -]?[0-9]{5}'
home='/(Users|home)/[a-z][a-z0-9._-]+'
# Made-up home folders for tests, mockups and comments: /Users/example, /Users/madeup, /Users/other, /Users/name.
fake_home='/(Users|home)/(example|examples|example2|madeup|other|name)([^a-z0-9._-]|$)'
allowed="@example\.(com|org)|noreply|@[0-9]x\.|$fake_home"

found=$(grep -rnIE "$email|$phone|$home" . --exclude-dir=.git --exclude-dir=.build | grep -vE "$allowed")
if [ -n "$found" ]; then
    echo "Personal data found:"
    echo "$found"
    exit 1
fi
