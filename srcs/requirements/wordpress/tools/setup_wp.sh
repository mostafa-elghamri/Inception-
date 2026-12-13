#!/bin/bash
set -e

DB_PASSWORD=$(cat /run/secrets/db_password)
WP_PATH=/var/www/html

# wait for mariadb
until nc -z mariadb 3306; do sleep 2; done

if [ ! -f "$WP_PATH/wp-login.php" ]; then

    wp core download --path=$WP_PATH --allow-root

    wp config create \
        --path=$WP_PATH \
        --dbname=$WORDPRESS_DB_NAME \
        --dbuser=$WORDPRESS_DB_USER \
        --dbpass=$DB_PASSWORD \
        --dbhost=$WORDPRESS_DB_HOST \
        --allow-root

    wp core install \
        --path=$WP_PATH \
        --url=https://$DOMAIN_NAME \
        --title=Inception \
        --admin_user=$WP_ADMIN_USER \
        --admin_password=$WP_ADMIN_PASSWORD \
        --admin_email=$WP_ADMIN_EMAIL \
        --skip-email \
        --allow-root

    wp user create $WP_USER $WP_USER_EMAIL \
        --user_pass=$WP_USER_PASSWORD \
        --role=author \
        --path=$WP_PATH \
        --allow-root

    chown -R www-data:www-data $WP_PATH
fi
exec php-fpm7.4 -F 




