import * as reviewService from '../services/reviewService.js';
import asyncHandler from '../utils/asyncHandler.js';
import { ok, created, paginated } from '../utils/apiResponse.js';

export const create = asyncHandler(async (req, res) =>
  created(res, { review: await reviewService.createReview(req.user._id, req.body) },
    'Review submitted and pending moderation'));

export const voteHelpful = asyncHandler(async (req, res) =>
  ok(res, { review: await reviewService.voteHelpful(req.user._id, req.params.id) }, 'Vote recorded'));

export const remove = asyncHandler(async (req, res) => {
  await reviewService.deleteReview(req.params.id, req.user);
  return ok(res, {}, 'Review deleted');
});

// ---- Admin ----

export const adminList = asyncHandler(async (req, res) =>
  paginated(res, await reviewService.adminListReviews(req.query)));

export const adminModerate = asyncHandler(async (req, res) => {
  const review = await reviewService.moderateReview(req.params.id, req.body, req.user);
  res.locals.auditResourceId = review._id.toString();
  res.locals.auditMeta = { status: req.body.status };
  return ok(res, { review }, `Review ${req.body.status}`);
});
