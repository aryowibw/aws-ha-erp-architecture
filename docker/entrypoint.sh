#!/bin/sh
set -e
role=${1:-api}

if [ "$role" = "api" ]; then
    php artisan config:cache
    php artisan route:cache
    php-fpm -D
    exec nginx -g "daemon off;"
elif [ "$role" = "worker" ]; then
    exec php artisan queue:work sqs --sleep=2 --tries=3 --max-jobs=1000
else
    exec "$@"
fi
