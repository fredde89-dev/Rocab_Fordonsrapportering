import fs from 'fs';
import path from 'path';
import { createClient } from '@supabase/supabase-js';
import { env } from '../config/env.js';

let supabaseClient;

function sanitizeFilename(filename) {
  return filename.replace(/[^a-zA-Z0-9._-]/g, '_');
}

function buildFileName(originalName) {
  const timestamp = Date.now();
  const sanitized = sanitizeFilename(originalName || 'image.jpg');
  return `${timestamp}-${sanitized}`;
}

function ensureLocalUploadDir() {
  if (!fs.existsSync(env.uploadDir)) {
    fs.mkdirSync(env.uploadDir, { recursive: true });
  }
}

function getSupabaseClient() {
  if (!env.supabaseUrl || !env.supabaseServiceRoleKey) {
    return null;
  }

  if (!supabaseClient) {
    supabaseClient = createClient(env.supabaseUrl, env.supabaseServiceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
  }

  return supabaseClient;
}

function publicUrlForObject(objectName) {
  const baseUrl = env.supabaseUrl.replace(/\/+$/, '');
  const bucket = encodeURIComponent(env.supabaseStorageBucket);
  const objectPath = objectName.split('/').map(encodeURIComponent).join('/');
  return `${baseUrl}/storage/v1/object/public/${bucket}/${objectPath}`;
}

export async function saveUploadedImage(file) {
  const fileName = buildFileName(file.originalname);
  const objectName = `reports/${fileName}`;
  const supabase = getSupabaseClient();

  if (supabase) {
    const { error } = await supabase.storage
      .from(env.supabaseStorageBucket)
      .upload(objectName, file.buffer, {
        contentType: file.mimetype || 'application/octet-stream',
        upsert: true,
      });

    if (error) {
      throw error;
    }

    return {
      imageUrl: publicUrlForObject(objectName),
      storage: 'supabase',
      objectName,
    };
  }

  // Lokal fallback för utveckling utan Supabase-konfiguration.
  ensureLocalUploadDir();
  const localPath = path.resolve(env.uploadDir, fileName);
  await fs.promises.writeFile(localPath, file.buffer);

  return {
    imageUrl: `/uploads/${fileName}`,
    storage: 'local',
  };
}
