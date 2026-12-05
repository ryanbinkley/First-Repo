# Bank feed setup

This page is for whoever wires up the hub (n8n). It covers getting the bank's daily BAI2 files into Radar's
database without anyone moving them by hand.

```
Northrim SFTP ──(n8n, each business morning)──► bank_inbox_drop(name, content) ──► Radar's database
                                                     │
                                                     └── the database reads, sorts and stores the file itself
```

The hub only delivers the file. It can't read the file back, look at transactions, or change anything. Reading,
sorting with Radar's rules, and checking that the balances tie all happen inside the database. They follow exactly
the same rules as a file dropped into Radar by hand, so a file that arrives both ways is never counted twice.

## 1. The courier login (a Radar admin does this once)

In the Supabase SQL editor:

```sql
alter role bank_courier with login password '<strong password>';
```

* Connect through the connection pooler (Project → **Connect** → *Transaction pooler*, port 6543), SSL required.
  The user name is `bank_courier.<project-ref>`.
* This login can run one function, `bank_inbox_drop`, and nothing else. It can't read any table or view, not even
  the files it delivered. Keep it separate from the `radar_hub` login.
* Share the password through a password manager, not chat or email.

## 2. The n8n workflow

1. **Schedule trigger**: business days, after Northrim's file is ready (agree the time with Northrim). Add a second
   run a couple of hours later, in case the first file was late.
2. **SFTP: list** Northrim's outbox folder, then **SFTP: download** each file as text.
3. **Postgres** (courier credentials), once per file:
   ```sql
   select public.bank_inbox_drop($1, $2);   -- $1 = file name, $2 = the file's text exactly as downloaded
   ```
   Send the text unchanged (UTF-8, line endings as they are). Files over 5 MB are refused.
   Sending every file in the folder on every run is fine: a file the database already has comes back as
   `duplicate` and nothing changes.
4. **Check the answer** and alert the finance team by email or chat when `status` is `error` or `needs_attention`:

   | `status` | Meaning |
   |---|---|
   | `imported` | Read, sorted and stored. Counts: `transactions`, `newTransactions`, `alreadyKnown`, `uncategorized` |
   | `needs_attention` | Stored, but something is off (control totals, a balance that doesn't tie, no trailer). `message` says what |
   | `error` | Couldn't be read, so nothing from it was stored. The original is kept for an admin to look at |
   | `duplicate` | This exact file was already received |

5. **Turn off saved execution data for successful runs** in the workflow's settings, or prune it daily. The files
   contain full account numbers, and n8n otherwise keeps a copy of each one in its execution log. Don't save the
   files anywhere else either.

**Testing the connection.** Run `select public.bank_inbox_drop('test', '');`. It should fail with "The file is
empty", which proves the login and permission work without storing anything. Don't send the test file from this
repository: it would put sample transactions into the real books.

## 3. A late-file alert (radar_hub login)

The `radar_hub` login can read the logbook, `reporting.bank_feed`, which has no file contents or transaction
descriptions:

```sql
select max(received_at) as last_file from reporting.bank_feed;                       -- nothing today by mid-morning? alert
select received_at, file_name, status, message from reporting.bank_feed
 where received_at > now() - interval '3 days' order by received_at desc;           -- recent files and any problems
```

## What people see

Radar's **Bank import** tab shows a **Bank feed** box once files start arriving: the date the bank has sent
activity through, the last file, and any file that needs a look. To close the week, an editor clicks **Close
the week ending … from the bank feed**. That opens the usual review screen: sort anything without a category,
then use the week's actuals. Dropping files into Radar by hand still works the same way.

Admins can see the original files in the `bank_inbox` table. After a fix, one can be run through again: from
Radar's API, `bank_inbox_reprocess(id)`; from the SQL editor, `select public.bank_inbox_run('<id>');`.
