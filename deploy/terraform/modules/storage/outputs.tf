output "bucket_names" {
  value = { for k, b in google_storage_bucket.bucket : k => b.name }
}
output "logs_bucket" { value = one(google_storage_bucket.logs[*].name) }
output "backups_sa_email" { value = one(google_service_account.backups[*].email) }
