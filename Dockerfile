# ENA-AgriPilot en ligne : l'interface et le serveur dans une seule image, à la même
# adresse. Voir docs/guides/METTRE_EN_LIGNE_RAILWAY.md.

# 1. L'interface (Flutter)
FROM debian:bookworm-slim AS interface
RUN apt-get update \
  && apt-get install -y --no-install-recommends ca-certificates curl git unzip xz-utils \
  && rm -rf /var/lib/apt/lists/*
# La même version que dans .github/workflows/ci.yml.
RUN git clone --quiet --depth 1 --branch 3.41.9 https://github.com/flutter/flutter.git /opt/flutter
ENV PATH="/opt/flutter/bin:${PATH}"
RUN flutter precache --web
WORKDIR /app
COPY frontend/pubspec.yaml frontend/pubspec.lock ./
RUN flutter pub get
COPY frontend/ ./
RUN flutter build web --release --no-web-resources-cdn --no-wasm-dry-run \
  && find build/web -name "*.symbols" -delete

# 2. Le serveur (NestJS)
FROM node:22-alpine AS serveur
WORKDIR /app
COPY backend/package.json backend/package-lock.json ./
RUN npm ci --ignore-scripts --no-audit --no-fund
COPY backend/ ./
RUN npm run build && npm prune --omit=dev --ignore-scripts

# 3. Ce qui part en ligne
FROM node:22-alpine
WORKDIR /app
ENV NODE_ENV=production DB_SSL=true DB_SSL_REJECT_UNAUTHORIZED=true
COPY --from=serveur /app/node_modules ./node_modules
COPY --from=serveur /app/dist ./dist
COPY --from=interface /app/build/web ./public
USER node
EXPOSE 3002
CMD ["node", "dist/main.js"]
