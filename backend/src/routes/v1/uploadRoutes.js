import { Router } from 'express';
import multer from 'multer';
import path from 'node:path';
import fs from 'node:fs';
import crypto from 'node:crypto';
import { env } from '../../config/env.js';
import { authenticate } from '../../middleware/auth.js';
import { requireStaff } from '../../middleware/rbac.js';
import ApiError from '../../utils/ApiError.js';
import { created } from '../../utils/apiResponse.js';

const router = Router();

const uploadDir = path.resolve(env.uploads.dir);
fs.mkdirSync(uploadDir, { recursive: true });

const ALLOWED = new Set(['image/jpeg', 'image/png', 'image/webp', 'image/avif']);
const EXT = { 'image/jpeg': '.jpg', 'image/png': '.png', 'image/webp': '.webp', 'image/avif': '.avif' };

const storage = multer.diskStorage({
  destination: (_req, _file, cb) => cb(null, uploadDir),
  filename: (_req, file, cb) => {
    // Never trust the client filename — generate a random safe name.
    cb(null, `${Date.now()}-${crypto.randomBytes(8).toString('hex')}${EXT[file.mimetype] || '.bin'}`);
  },
});

const upload = multer({
  storage,
  limits: { fileSize: env.uploads.maxFileSizeMb * 1024 * 1024, files: 8 },
  fileFilter: (_req, file, cb) => {
    if (!ALLOWED.has(file.mimetype)) return cb(ApiError.badRequest('Only JPEG/PNG/WebP/AVIF images are allowed'));
    return cb(null, true);
  },
});

/** Staff-only image upload for products, brands, categories, banners. */
router.post('/images', authenticate, requireStaff, upload.array('images', 8), (req, res) => {
  const files = (req.files || []).map((f) => ({
    url: `${env.appUrl}/uploads/${f.filename}`,
    filename: f.filename,
    size: f.size,
    mimeType: f.mimetype,
  }));
  return created(res, { files }, 'Images uploaded');
});

export default router;
