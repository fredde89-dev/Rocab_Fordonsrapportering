import { Router } from 'express';
import { authMiddleware } from '../middleware/authMiddleware.js';
import { requireRoles } from '../middleware/roleMiddleware.js';
import { companyHistory, deleteHistoryEntry } from '../controllers/history.controller.js';

const router = Router();

router.use(authMiddleware);
router.get('/', requireRoles('verkstad'), companyHistory);
router.delete('/:id', requireRoles('arbetsledare'), deleteHistoryEntry);

export default router;
