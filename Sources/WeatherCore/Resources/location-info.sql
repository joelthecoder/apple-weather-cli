SELECT r.time_stamp AS timestamp,
       r.request_key AS requestKey,
       CAST(d.receiver_data AS TEXT) AS filename
FROM cfurl_cache_response r
JOIN cfurl_cache_receiver_data d USING(entry_ID)
WHERE r.request_key LIKE 'https://weatherkit.apple.com/api/v2/weather/%'
  AND r.request_key LIKE '%locationInfo%'
  AND d.isDataOnFS = 1
ORDER BY r.time_stamp DESC, r.entry_ID DESC;
