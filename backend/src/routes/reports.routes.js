import { Router } from 'express';
import multer from 'multer';
import { authMiddleware } from '../middleware/authMiddleware.js';
import { requireRoles } from '../middleware/roleMiddleware.js';
import { createReport, deleteReport, getReport, listReports, myReports, updateReport, updateReportStatus } from '../controllers/reports.controller.js';
import { uploadReportImage } from '../controllers/images.controller.js';

const upload = multer({
  storage: multer.memoryStorage(),
  limits: {
    fileSize: 10 * 1024 * 1024,
  },
});

const router = Router();

router.use(authMiddleware);
router.post('/:id/images', requireRoles('chaufför'), upload.single('image'), uploadReportImage);
router.get('/', requireRoles('verkstad'), listReports);
router.get('/my', requireRoles('chaufför'), myReports);
router.get('/:id', requireRoles('chaufför'), getReport);
router.post('/', requireRoles('chaufför'), createReport);
router.patch('/:id', requireRoles('chaufför'), updateReport);
router.patch('/:id/status', requireRoles('verkstad'), updateReportStatus);
router.delete('/:id', requireRoles('verkstad'), deleteReport);

export default router;
