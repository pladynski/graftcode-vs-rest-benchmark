#!/bin/bash
# gg's PHP launcher needs a Thread-Safe (ZTS) libphp.so; Debian ships NTS only. Builds PHP 8.5 ZTS embed into /opt/php-zts-8.5
set -e; V=${PHPV:-8.5.13}; D=$(cd "$(dirname "$0")" && pwd)/php-zts-src; mkdir -p $D; cd $D
[ -d php-$V ] || { curl -sSL -o php-$V.tar.xz https://www.php.net/distributions/php-$V.tar.xz; tar xf php-$V.tar.xz; }
cd php-$V && ./configure --prefix=/opt/php-zts-8.5 --enable-zts --enable-embed=shared --disable-cgi --without-sqlite3 --without-pdo-sqlite \
  --disable-dom --disable-xml --disable-simplexml --disable-xmlreader --disable-xmlwriter --without-libxml && make -j$(nproc) && sudo make install
