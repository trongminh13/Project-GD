FROM ghcr.io/adrianjagielak/flutter:3.50.3 AS build
WORKDIR /app

ARG DEMO_MODE=false
ARG API_BASE_URL=""
ARG GCS_PUBLIC_BASE_URL=""

COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get

COPY . .
RUN touch .env && if [ -n "${API_BASE_URL}" ]; then \
      flutter build web --release --no-wasm-dry-run --dart-define=DEMO_MODE=${DEMO_MODE} --dart-define=API_BASE_URL=${API_BASE_URL} --dart-define=GCS_PUBLIC_BASE_URL=${GCS_PUBLIC_BASE_URL}; \
    else \
      flutter build web --release --no-wasm-dry-run --dart-define=DEMO_MODE=${DEMO_MODE} --dart-define=GCS_PUBLIC_BASE_URL=${GCS_PUBLIC_BASE_URL}; \
    fi

FROM nginx:alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/build/web /usr/share/nginx/html
RUN find /usr/share/nginx/html -type f \
    \( -name '*.js' -o -name '*.css' -o -name '*.wasm' -o -name '*.json' -o -name '*.svg' -o -name '*.otf' -o -name '*.ttf' \) \
    -exec gzip -k -9 {} +

EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
