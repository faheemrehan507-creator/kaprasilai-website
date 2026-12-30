APK files that kaprasilai.pk gives people to download. They are built by the kapra-silai-mobile repository
("Build the three Android apps") and copied here signed. File names must stay the same: the site links to them.
KapraSilai.apk and DarziKhata.apk are copies of the Order and Darzi apps, kept so links shared before 30 Dec 2026 still work.

Signing (since build 65, 30 Dec 2026): all three apps use the upload key. The Order app is also signed with its old key for
Android 8.1 and older, with a signing lineage (key rotation), so installed copies update. Sign every later Order build the same
way: `apksigner sign <old key> --next-signer <upload key> --lineage kaprasilai-order-lineage`. The lineage file is kept next to the upload key.
