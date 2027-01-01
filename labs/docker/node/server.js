const express = require("express");

const app = express();
app.get("/", (_req, res) => res.send("hello from node\n"));
const server = app.listen(8080, () => console.log("listening on 8080"));

// node ที่เป็น PID 1 จะไม่ปิดเองเมื่อได้ SIGTERM ต้องเขียนรับเอง
process.on("SIGTERM", () => server.close(() => process.exit(0)));
