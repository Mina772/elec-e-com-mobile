import mongoose from 'mongoose';
import { env } from './env.js';
import logger from './logger.js';

mongoose.set('strictQuery', true);

export const connectDB = async (uri = env.mongoUri) => {
  const conn = await mongoose.connect(uri, {
    autoIndex: !env.isProduction,
    serverSelectionTimeoutMS: 10000,
  });
  logger.info(`MongoDB connected: ${conn.connection.host}/${conn.connection.name}`);
  return conn;
};

export const disconnectDB = async () => {
  await mongoose.disconnect();
  logger.info('MongoDB disconnected');
};

export default connectDB;
