FROM node:lts-alpine AS base
WORKDIR /app

# Pull Alpine security updates, including OpenSSL 3.5.5-r0 or later
# for CVE-2025-15467 and CVE-2025-11187
RUN apk upgrade --no-cache

# Create non-root user
RUN addgroup -g 1001 -S nodejs && \
    adduser -S appuser -u 1001 && \
    chown -R appuser:nodejs /app
USER appuser

# === Download production environment dependencies ===
FROM base AS deps
COPY package*.json ./
RUN npm install --only=prod --no-audit --no-fund --no-optional --ignore-scripts && \
    npm cache clean --force

FROM base AS builder
COPY package*.json ./
RUN npm install --no-audit --no-fund --no-optional --ignore-scripts

RUN mkdir -p public

COPY . .
RUN npm run build

# === Build final image ===
FROM base AS final
COPY --from=deps /app/node_modules ./node_modules
COPY --from=builder /app/build ./build

COPY --from=builder /app/public ./public

# Azure Container Apps expects port 8080 by default
EXPOSE 8080
# Run with streamable HTTP transport, bind to all interfaces for container networking
CMD ["node", "build/index.js", "-t", "streamable", "-h", "0.0.0.0", "-p", "8080"]
