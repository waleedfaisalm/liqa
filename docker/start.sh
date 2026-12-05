#!/bin/sh
# يعمل عند كل تشغيل للحاوية: تجهيز القاعدة والبيانات ثم تشغيل الخادم
set -e
cd /app
php artisan optimize:clear >/dev/null 2>&1 || true

if [ "${DB_CONNECTION:-sqlite}" = "sqlite" ]; then
    mkdir -p database
    touch "${DB_DATABASE:-/app/database/database.sqlite}"
fi

php artisan storage:link --force >/dev/null 2>&1 || true
php artisan migrate --force
php artisan liqa:bootstrap

# حذف بيانات التجربة مرة واحدة: اضبط LIQA_CLEAN_DEMO=1 (واختياريًا LIQA_CLEAN_ALSO ببريد أو أكثر مفصولة بفاصلة)
# ثم احذف المتغير بعد أول تشغيل. وأوقف LIQA_DEMO حتى لا تُنشأ البيانات مجددًا.
if [ "${LIQA_CLEAN_DEMO:-0}" = "1" ]; then
    if [ -n "${LIQA_CLEAN_ALSO:-}" ]; then
        php artisan liqa:clean-demo --force --also="$LIQA_CLEAN_ALSO" || true
    else
        php artisan liqa:clean-demo --force || true
    fi
fi

if [ "${LIQA_DEMO:-0}" = "1" ]; then
    php artisan liqa:demo-events || true
fi

# أحداث واقعية باسم المالك (مرة واحدة): اضبط LIQA_SHOWCASE=1 ثم احذف المتغير بعد أول تشغيل
if [ "${LIQA_SHOWCASE:-0}" = "1" ]; then
    php artisan liqa:showcase-events || true
fi

# اختبار مؤقت: LIQA_TEST_ATTENDANCE=رقم_الحدث ثم احذف المتغير بعد التجربة
if [ -n "${LIQA_TEST_ATTENDANCE:-}" ]; then
    php artisan liqa:test-attendance "$LIQA_TEST_ATTENDANCE" || true
fi

php artisan config:cache
php artisan route:cache
php artisan view:cache

# Render (and similar hosts) refuse to exec binaries carrying file capabilities
# (setcap CAP_NET_BIND_SERVICE) -> "Operation not permitted". On a high port the
# capability is not needed, so run a plain copy (cp does not copy xattrs).
if [ "${PORT:-80}" -ge 1024 ]; then
  cp "$(command -v frankenphp)" /tmp/frankenphp-nocap
  chmod +x /tmp/frankenphp-nocap
  exec /tmp/frankenphp-nocap run --config /etc/frankenphp/Caddyfile
fi
exec frankenphp run --config /etc/frankenphp/Caddyfile
