import mongoose from 'mongoose';
import { Review, Product, Order } from '../models/index.js';
import ApiError from '../utils/ApiError.js';
import { parsePagination } from '../utils/pagination.js';
import { ORDER_STATUS } from '../domain/orderStateMachine.js';

/** Recompute a product's denormalized rating from approved reviews. */
const recomputeProductRating = async (productId) => {
  const [agg] = await Review.aggregate([
    { $match: { product: new mongoose.Types.ObjectId(productId), status: 'approved' } },
    { $group: { _id: null, avg: { $avg: '$rating' }, count: { $sum: 1 } } },
  ]);
  await Product.updateOne(
    { _id: productId },
    { $set: { ratingAverage: agg?.avg || 0, reviewCount: agg?.count || 0 } }
  );
};

export const createReview = async (userId, { productId, rating, title, comment, images = [] }) => {
  const product = await Product.findOne({ _id: productId, deletedAt: null });
  if (!product) throw ApiError.notFound('Product not found');

  const existing = await Review.findOne({ user: userId, product: productId });
  if (existing) throw ApiError.conflict('You have already reviewed this product');

  // Verified purchase: user has a delivered order containing this product.
  const deliveredOrder = await Order.findOne({
    user: userId,
    status: ORDER_STATUS.DELIVERED,
    'items.product': productId,
  }).select('_id');

  const review = await Review.create({
    user: userId,
    product: productId,
    order: deliveredOrder?._id || null,
    rating, title, comment, images,
    isVerifiedPurchase: Boolean(deliveredOrder),
    status: 'pending',
  });
  return review;
};

export const listProductReviews = async (productId, query) => {
  const { page, limit, skip } = parsePagination(query, { defaultLimit: 10 });
  const sort = { helpful: { helpfulVotes: -1 }, newest: { createdAt: -1 }, rating_desc: { rating: -1 }, rating_asc: { rating: 1 } }[query.sort] || { createdAt: -1 };
  const filter = { product: productId, status: 'approved' };
  if (query.rating) filter.rating = Number(query.rating);
  const [items, total, distribution] = await Promise.all([
    Review.find(filter).sort(sort).skip(skip).limit(limit).populate('user', 'name avatar').lean(),
    Review.countDocuments(filter),
    Review.aggregate([
      { $match: { product: new mongoose.Types.ObjectId(productId), status: 'approved' } },
      { $group: { _id: '$rating', count: { $sum: 1 } } },
    ]),
  ]);
  return { items, total, page, limit, distribution: Object.fromEntries(distribution.map((d) => [d._id, d.count])) };
};

export const voteHelpful = async (userId, reviewId) => {
  const review = await Review.findOneAndUpdate(
    { _id: reviewId, status: 'approved', votedBy: { $ne: userId } },
    { $inc: { helpfulVotes: 1 }, $addToSet: { votedBy: userId } },
    { new: true }
  );
  if (!review) throw ApiError.conflict('You have already voted or the review is unavailable');
  return review;
};

export const moderateReview = async (reviewId, { status, note }, moderator) => {
  if (!['approved', 'rejected'].includes(status)) throw ApiError.badRequest('Invalid moderation status');
  const review = await Review.findById(reviewId);
  if (!review) throw ApiError.notFound('Review not found');
  review.status = status;
  review.moderatedBy = moderator._id;
  review.moderationNote = note || null;
  await review.save();
  await recomputeProductRating(review.product);
  return review;
};

export const deleteReview = async (reviewId, requester) => {
  const review = await Review.findById(reviewId);
  if (!review) throw ApiError.notFound('Review not found');
  const isOwner = review.user.toString() === requester._id.toString();
  const isModerator = requester.role !== 'customer';
  if (!isOwner && !isModerator) throw ApiError.forbidden();
  await review.deleteOne();
  await recomputeProductRating(review.product);
};

export const adminListReviews = async (query) => {
  const { page, limit, skip } = parsePagination(query);
  const filter = {};
  if (query.status) filter.status = query.status;
  if (query.product) filter.product = query.product;
  const [items, total] = await Promise.all([
    Review.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit)
      .populate('user', 'name email').populate('product', 'name slug').lean(),
    Review.countDocuments(filter),
  ]);
  return { items, total, page, limit };
};

export default { createReview, listProductReviews, voteHelpful, moderateReview, deleteReview, adminListReviews };
