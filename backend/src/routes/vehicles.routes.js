import { Router } from 'express';
import multer from 'multer';
import { authMiddleware } from '../middleware/authMiddleware.js';
import { requireRoles } from '../middleware/roleMiddleware.js';
import {
  archiveVehicle,
  createVehicle,
  deleteVehicle,
  getVehicle,
  importVehiclesSpreadsheet,
  listVehicles,
  unarchiveVehicle,
  updateVehicle,
} from '../controllers/vehicles.controller.js';
import { vehicleHistory } from '../controllers/history.controller.js';

const router = Router();
const upload = multer({ storage: multer.memoryStorage() });

router.use(authMiddleware);
router.get('/', requireRoles('chaufför'), listVehicles);
router.get('/:id', requireRoles('chaufför'), getVehicle);
router.get('/:id/history', requireRoles('verkstad'), vehicleHistory);
router.post('/', requireRoles('arbetsledare'), createVehicle);
router.post('/import', requireRoles('arbetsledare'), upload.single('file'), importVehiclesSpreadsheet);
router.patch('/:id', requireRoles('arbetsledare'), updateVehicle);
router.patch('/:id/archive', requireRoles('arbetsledare'), archiveVehicle);
router.patch('/:id/unarchive', requireRoles('arbetsledare'), unarchiveVehicle);
router.delete('/:id', requireRoles('arbetsledare'), deleteVehicle);

export default router;
