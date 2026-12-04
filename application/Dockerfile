
# STAGE 1: BUILDER
FROM node:22-alpine AS builder

WORKDIR /app

COPY package*.json ./

RUN npm ci --omit=dev && npm cache clean --force


# STAGE 2: PRODUCTION
FROM node:22-alpine AS production

WORKDIR /app

ENV NODE_ENV=production
ENV PORT=3000

# Create non-root user with automatically assigned IDs
RUN addgroup -S appgroup && \
    adduser -S -G appgroup appuser

# Copy dependencies
COPY --from=builder --chown=appuser:appgroup /app/node_modules ./node_modules

# Copy application
COPY --chown=appuser:appgroup src ./src

COPY --chown=appuser:appgroup package*.json ./

# Run without root privileges
USER appuser

EXPOSE 3000

CMD ["node", "src/app.js"]
