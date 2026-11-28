import type { ReactNode } from "react";

export const metadata = {
  title: "RankForge AI",
  description: "Verified practice questions for JEE Main",
};

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}
