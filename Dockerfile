FROM node:22-alpine

WORKDIR /usr/src/app

# Copier les fichiers de dépendances
COPY package.json package-lock.json* ./

# Installer les dépendances de production uniquement
RUN npm ci --omit=dev

# Copier le code source
COPY . .

EXPOSE 3001

CMD ["npm", "start"]