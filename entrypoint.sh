#!/bin/sh

# $TOKEN_NAME represents an environment variable passed to the container at runtime
# This script copies the contents of that environment variable to shiny-server,
# then runs the shiny-server. The shiny-server does not pass existing
# environment variables to the running web app, so we must use .Renviron

echo "DB_TOKEN=$DB_TOKEN" >> /srv/shiny-server/.Renviron
echo "DB_HOST=$DB_HOST" >> /srv/shiny-server/.Renviron
/usr/bin/shiny-server