export default function Loading() {
  return (
    <div className="page-stack" aria-busy="true" aria-label="در حال دریافت اطلاعات">
      <div className="skeleton skeleton-title" />
      <div className="skeleton skeleton-line" />
      <div className="skeleton skeleton-table" />
    </div>
  );
}
