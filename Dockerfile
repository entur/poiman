FROM oven/bun:1.5-alpine@sha256:7e147893b5d516a55e86dddb9e2613c9ff255533f43d88ae870f5fc86e897645 AS build
WORKDIR /app

COPY package.json bun.lock* ./
# preinstall refuses any installer but bun; it needs the script present.
COPY scripts ./scripts
# Production deps only: bun's bundler is built into the runtime, and the client
# build pulls nothing from devDependencies, so this doubles as the runtime
# node_modules copied into the distroless stage below.
RUN bun install --frozen-lockfile --production

COPY tsconfig.json ./
COPY src ./src
RUN bun run build

# Local-development target (docker-compose builds this). Alpine keeps a shell
# for compose's `sh -c` watcher command; the distroless prod stage has none.
# Source is bind-mounted at runtime; the baked node_modules is used as-is.
FROM oven/bun:1.5-alpine@sha256:7e147893b5d516a55e86dddb9e2613c9ff255533f43d88ae870f5fc86e897645 AS dev
WORKDIR /app
COPY package.json bun.lock* ./
COPY scripts ./scripts
RUN bun install --frozen-lockfile
EXPOSE 8080

FROM oven/bun:1.5-distroless@sha256:68cb4fac8a13b70a8f4921ef471fef7978959debf5b7381210665a873b354df2
WORKDIR /app

ENV NODE_ENV=production PORT=8080

COPY --from=build --chown=nonroot:nonroot /app/node_modules ./node_modules
COPY --from=build --chown=nonroot:nonroot /app/dist ./dist
COPY --chown=nonroot:nonroot package.json ./
COPY --chown=nonroot:nonroot src ./src

EXPOSE 8080
USER nonroot

# Base image ENTRYPOINT is ["bun"]; pass the server entry as its argument.
CMD ["src/server/server.ts"]
