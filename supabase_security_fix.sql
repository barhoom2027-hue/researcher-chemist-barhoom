-- إصلاح أمان Supabase لموقع الباحث الكيميائي إبراهيم الصوفي
-- نفّذ هذا الملف في Supabase > SQL Editor > New query > Run.
-- لا يحذف الملفات أو سجلات المكتبة أو حساب المسؤول.
-- يقيّد رفع الزوار بمجلد visitor/ فقط، ويحذف السياسات المكررة.

begin;

-- ضبط حد الرفع فقط. لا نغيّر حالة public/private للمخزن تلقائياً
-- لأن تحويله إلى public قد يكشف ملفات الزوار المعلقة.
update storage.buckets
set file_size_limit = 10485760
where id = 'research-files';

-- 1) تقييد رفع الزوار: لا يمكن للزائر الرفع خارج مجلد visitor/.
drop policy if exists "Visitors upload research files" on storage.objects;
create policy "Visitors upload research files"
on storage.objects
for insert
to anon, authenticated
with check (
  bucket_id = 'research-files'
  and (storage.foldername(name))[1] = 'visitor'
);

-- 2) إزالة سياسات القراءة العامة المكررة فقط.
drop policy if exists "Public downloads research files" on storage.objects;
-- إزالة سياسة الحذف المكررة مع الإبقاء على السياسة الإدارية الأخرى.
drop policy if exists "Admin deletes research files" on storage.objects;

-- 3) ضمان صلاحية القراءة العامة لملفات المكتبة.
drop policy if exists "Public read research files" on storage.objects;
create policy "Public read research files"
on storage.objects
for select
to anon, authenticated
using (bucket_id = 'research-files');

-- 4) ضمان أن سجلات الملفات التي يضيفها الزوار تبقى غير معتمدة،
-- مع فرض حدود البيانات ومسار التخزين.
drop policy if exists "Visitors submit files for review" on public.research_files;
create policy "Visitors submit files for review"
on public.research_files
for insert
to anon, authenticated
with check (
  approved = false
  and char_length(trim(uploader_name)) between 1 and 80
  and char_length(trim(title)) between 1 and 140
  and char_length(coalesce(description, '')) <= 1000
  and file_size between 1 and 10485760
  and (storage_path like 'visitor/%')
);

commit;

-- 5) تقرير تحقق: راجع أن سياسة الرفع الوحيدة للزوار تفرض visitor/.
select policyname, cmd, roles, qual, with_check
from pg_policies
where schemaname = 'storage'
  and tablename = 'objects'
  and (
    policyname ilike '%visitor%'
    or policyname ilike '%research files%'
    or policyname ilike '%research-files%'
  )
order by policyname;

select policyname, cmd, roles, qual, with_check
from pg_policies
where schemaname = 'public'
  and tablename = 'research_files'
order by policyname;
