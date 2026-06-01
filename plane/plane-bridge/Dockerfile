FROM node:20-alpine

WORKDIR /app

# Corporate network: disable SSL verification during npm install only
RUN npm config set strict-ssl false
COPY package.json package-lock.json* ./
RUN npm install --omit=dev
RUN npm config set strict-ssl true

COPY src/ ./src/

EXPOSE 3000

CMD ["node", "src/index.js"]
