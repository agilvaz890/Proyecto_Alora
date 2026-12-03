# Utilizamos la última imagen de ubuntu como imagen base
FROM ubuntu:latest

# Establecemos el timezone
ENV TZ=Europe/Madrid

# Instalamos Apache y PHP
RUN apt update && \
apt -y upgrade && \
apt -qq -y install apache2 \
php libapache2-mod-php

# Copiamos la configuración personalizada de Apache
COPY ./config/apache2.conf /etc/apache2/apache2.conf
 
# Instalamos los paquetes del sistema necesarios para Laravel
RUN apt-get update && \
    apt-get install -y \
        apache2 \
        php \
        libapache2-mod-php \
        php-cli \
        php-common \
        php-mysql \
        php-pgsql \
        php-gd \
        php-zip \
        php-bcmath \
        php-mbstring \
        php-xml \
        php-curl \
        php-intl \
        unzip \
        zip \
        git \
        curl \
        && rm -rf /var/lib/apt/lists/*

# Desactivamos el módulo autoindex y habilitamos rewrite
RUN a2dismod -f autoindex
RUN a2enmod rewrite

# Creamos directorios necesarios con permisos para el usuario de apache
RUN mkdir -p /var/run/apache2 /var/lock/apache2 /var/log/apache2
RUN chown -R www-data:www-data /var/run/apache2 /var/lock/apache2 /var/log/apache2

# Establecemos el directorio de trabajo en el directorio web raíz
WORKDIR /var/www/html/

# Copiamos la aplicación Laravel al directorio de trabajo del contenedor
COPY ./app /var/www/html/

# Instalamos Composer desde su imagen oficial
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

# Instalamos dependencias de producción de Laravel
RUN composer install --no-interaction --prefer-dist --optimize-autoloader

# Permisos necesarios para que Apache pueda escribir logs, caché y SQLite
RUN chown -R www-data:www-data \
    /var/www/html/storage \
    /var/www/html/bootstrap/cache \
    /var/www/html/database && \
    chmod -R 775 \
    /var/www/html/storage \
    /var/www/html/bootstrap/cache \
    /var/www/html/database

# Establecemos la raíz web de Apache en /var/www/html/public
ENV APACHE_DOCUMENT_ROOT=/var/www/html/public
RUN sed -ri -e 's!/var/www/html!${APACHE_DOCUMENT_ROOT}!g' /etc/apache2/sites-available/*.conf
RUN sed -ri -e 's!/var/www/!${APACHE_DOCUMENT_ROOT}!g' /etc/apache2/apache2.conf /etc/apache2/conf-available/*.conf

# Habilitamos el módulo SSL en Apache
RUN a2enmod ssl

# Copiamos la configuración del VirtualHost SSL y lo activamos
COPY ./config/alora-ssl.conf /etc/apache2/sites-available/alora-ssl.conf
RUN a2dissite 000-default && a2ensite alora-ssl

# Cambiamos de root al usuario www-data
USER www-data

# Ponemos el puerto 80 del contenedor en escucha
EXPOSE 80 443

# Levantamos el demonio de Apache
CMD ["apachectl", "-D", "FOREGROUND"]
