# Build context: cloud_functions/ (see .gcloudignore)
FROM node:22.23-slim AS build
WORKDIR /app
COPY functions/package.json functions/package-lock.json functions/tsconfig.json ./
RUN npm ci --no-audit --no-fund
COPY functions/src ./src
RUN npm run build && npm prune --omit=dev

FROM node:22.23-slim
ENV NODE_ENV=production
WORKDIR /app
COPY --from=build /app/package.json ./
COPY --from=build /app/node_modules ./node_modules
COPY --from=build /app/lib ./lib
COPY sweeper/start.js ./
RUN mkdir key && chown node:node key
USER node
CMD ["node", "start.js"]
