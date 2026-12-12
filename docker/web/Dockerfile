# syntax=docker/dockerfile:1

# Frontend bundle.
#
# Vite inlines VITE_* values into the bundle, so the browser-facing Reverb
# coordinates are fixed at build time. They must match the values end users
# expect (localhost:8081 with the default key); change them via build args if
# you publish images with a different public port layout.
FROM node:20-alpine AS assets

WORKDIR /app

COPY package.json package-lock.json ./
RUN npm ci --no-audit --no-fund

COPY . .

ARG VITE_APP_NAME="Open POS Printer Emulator"
ARG VITE_REVERB_APP_KEY=local-key
ARG VITE_REVERB_HOST=localhost
ARG VITE_REVERB_PORT=8081
ARG VITE_REVERB_SCHEME=http

ENV VITE_APP_NAME=$VITE_APP_NAME \
    VITE_REVERB_APP_KEY=$VITE_REVERB_APP_KEY \
    VITE_REVERB_HOST=$VITE_REVERB_HOST \
    VITE_REVERB_PORT=$VITE_REVERB_PORT \
    VITE_REVERB_SCHEME=$VITE_REVERB_SCHEME

RUN npm run build

# PHP dependencies. Installed without scripts so the build never needs a
# database; the package manifest is generated in the runtime stage below.
FROM composer:2 AS vendor

WORKDIR /app

COPY composer.json composer.lock ./
RUN composer install \
      --no-dev \
      --no-scripts \
      --no-interaction \
      --prefer-dist \
      --no-progress

FROM php:8.4-cli-alpine

RUN apk add --no-cache \
    bash \
    curl \
    git \
    icu-dev \
    libpq-dev \
    libzip-dev \
    nodejs \
    npm \
    oniguruma-dev \
    postgresql-dev \
    unzip \
    zip \
    $PHPIZE_DEPS \
  && docker-php-ext-install -j"$(nproc)" bcmath intl mbstring pcntl pdo pdo_pgsql pdo_sqlite zip \
  && apk del $PHPIZE_DEPS

COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

WORKDIR /var/www/html

COPY --from=vendor /app/vendor ./vendor
COPY . .
COPY --from=assets /app/public/build ./public/build

# Storage and cache directories are excluded from the build context, so they
# have to exist before the application writes logs, compiled views or the
# package manifest.
RUN mkdir -p \
      bootstrap/cache \
      storage/framework/cache \
      storage/framework/sessions \
      storage/framework/views \
      storage/logs \
  && php artisan package:discover --ansi

EXPOSE 8080

CMD ["php", "artisan", "serve", "--host=0.0.0.0", "--port=8080"]
