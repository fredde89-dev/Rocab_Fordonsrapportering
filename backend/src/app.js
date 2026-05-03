import express from 'express';
import cors from 'cors';
import path from 'path';
import authRoutes from './routes/auth.routes.js';
import usersRoutes from './routes/users.routes.js';
import vehiclesRoutes from './routes/vehicles.routes.js';
import reportsRoutes from './routes/reports.routes.js';
import servicesRoutes from './routes/services.routes.js';
import notificationsRoutes from './routes/notifications.routes.js';
import historyRoutes from './routes/history.routes.js';
import { env } from './config/env.js';

const app = express();

function normalizeOrigin(value) {
  return (value || '').trim().replace(/\/+$/, '').toLowerCase();
}

function escapeRegExp(value) {
  return value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

function originMatches(origin, allowedOrigin) {
  if (allowedOrigin === '*') return true;
  if (!allowedOrigin.includes('*')) {
    return origin === allowedOrigin;
  }

  const pattern = `^${escapeRegExp(allowedOrigin).replace(/\\\*/g, '.*')}$`;
  return new RegExp(pattern, 'i').test(origin);
}

const allowedOrigins = (env.allowedOrigins || []).map(normalizeOrigin);

const corsOptions = {
  origin(origin, callback) {
    if (!origin) {
      callback(null, true);
      return;
    }

    const normalizedOrigin = normalizeOrigin(origin);
    const isAllowed =
      allowedOrigins.length === 0 ||
      allowedOrigins.some((allowedOrigin) => originMatches(normalizedOrigin, allowedOrigin));

    if (isAllowed) {
      callback(null, true);
      return;
    }

    callback(new Error(`Origin not allowed by CORS: ${origin}`));
  },
  methods: ['GET', 'HEAD', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
  allowedHeaders: ['Content-Type', 'Authorization'],
  credentials: false,
  optionsSuccessStatus: 204,
};

app.use(cors(corsOptions));
app.options(/.*/, cors(corsOptions));
app.use(express.json({ limit: '10mb' }));
app.use('/uploads', express.static(path.resolve(env.uploadDir)));

app.get('/health', (_req, res) => {
  res.json({ status: 'ok' });
});

app.use('/api/auth', authRoutes);
app.use('/api/users', usersRoutes);
app.use('/api/vehicles', vehiclesRoutes);
app.use('/api/reports', reportsRoutes);
app.use('/api/services', servicesRoutes);
app.use('/api/notifications', notificationsRoutes);
app.use('/api/history', historyRoutes);

export default app;
