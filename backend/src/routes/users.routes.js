import { Router } from 'express';
import multer from 'multer';
import {
  createUser,
  deleteUser,
  importUsersSpreadsheet,
  listAssignableUsers,
  listUsers,
  updateUser,
} from '../controllers/users.controller.js';
import { authMiddleware } from '../middleware/authMiddleware.js';
import { requireRoles } from '../middleware/roleMiddleware.js';

const router = Router();
const upload = multer({ storage: multer.memoryStorage() });

router.use(authMiddleware);
router.get('/assignable', requireRoles('verkstad'), listAssignableUsers);
router.get('/', requireRoles('arbetsledare'), listUsers);
router.post('/', requireRoles('arbetsledare'), createUser);
router.post('/import', requireRoles('arbetsledare'), upload.single('file'), importUsersSpreadsheet);
router.patch('/:id', requireRoles('arbetsledare'), updateUser);
router.delete('/:id', requireRoles('arbetsledare'), deleteUser);

export default router;
