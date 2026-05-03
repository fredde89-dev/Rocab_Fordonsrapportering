import { Router } from 'express';
import { authMiddleware } from '../middleware/authMiddleware.js';
import { requireRoles } from '../middleware/roleMiddleware.js';
import { createService, deleteService, listServices, updateService } from '../controllers/services.controller.js';

const router = Router();

router.use(authMiddleware);
router.get('/', requireRoles('verkstad'), listServices);
router.post('/', requireRoles('verkstad'), createService);
router.patch('/:id', requireRoles('verkstad'), updateService);
router.put('/:id', requireRoles('verkstad'), updateService);
router.delete('/:id', requireRoles('verkstad'), deleteService);

export default router;
