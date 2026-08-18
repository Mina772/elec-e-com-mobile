/** Consistent success envelope: { success, data, message, meta? } */
export const ok = (res, data = {}, message = 'Operation completed successfully', meta) => {
  const body = { success: true, data, message };
  if (meta) body.meta = meta;
  return res.status(200).json(body);
};

export const created = (res, data = {}, message = 'Resource created successfully') =>
  res.status(201).json({ success: true, data, message });

export const noContent = (res) => res.status(204).send();

export const paginated = (res, { items, page, limit, total }, message = 'OK') =>
  res.status(200).json({
    success: true,
    data: { items },
    message,
    meta: {
      pagination: {
        page,
        limit,
        total,
        totalPages: Math.max(1, Math.ceil(total / limit)),
        hasNext: page * limit < total,
        hasPrev: page > 1,
      },
    },
  });

export default { ok, created, noContent, paginated };
