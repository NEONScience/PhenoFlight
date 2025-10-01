#!/bin/sh

echo "HOST=$HOST" >> /srv/shiny-server/.Renviron

/usr/bin/shiny-server