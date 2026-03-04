"use client";
import { useRef, useState } from "react";

interface Props {
  onSwipeLeft?: () => void;
  onSwipeRight?: () => void;
  onSwipeUp?: () => void;
  children: React.ReactNode;
}

export default function SwipeCard({ onSwipeLeft, onSwipeRight, onSwipeUp, children }: Props) {
  const startX = useRef(0);
  const startY = useRef(0);
  const [dragging, setDragging] = useState(false);
  const [offset, setOffset] = useState(0);
  const THRESHOLD = 80;

  const onTouchStart = (e: React.TouchEvent) => {
    startX.current = e.touches[0].clientX;
    startY.current = e.touches[0].clientY;
    setDragging(true);
  };

  const onTouchMove = (e: React.TouchEvent) => {
    if (!dragging) return;
    const dx = e.touches[0].clientX - startX.current;
    const dy = e.touches[0].clientY - startY.current;
    if (Math.abs(dx) > Math.abs(dy)) {
      setOffset(dx);
    }
  };

  const onTouchEnd = (e: React.TouchEvent) => {
    const dx = e.changedTouches[0].clientX - startX.current;
    const dy = e.changedTouches[0].clientY - startY.current;
    setDragging(false);
    setOffset(0);

    if (Math.abs(dx) > Math.abs(dy)) {
      if (dx > THRESHOLD && onSwipeRight) onSwipeRight();
      else if (dx < -THRESHOLD && onSwipeLeft) onSwipeLeft();
    } else {
      if (dy < -THRESHOLD && onSwipeUp) onSwipeUp();
    }
  };

  return (
    <div
      onTouchStart={onTouchStart}
      onTouchMove={onTouchMove}
      onTouchEnd={onTouchEnd}
      style={{
        transform: `translateX(${offset}px) rotate(${offset * 0.03}deg)`,
        transition: dragging ? "none" : "transform 0.3s ease",
      }}
    >
      {/* Swipe hint overlays */}
      {offset > 30 && (
        <div className="absolute top-4 left-4 z-10 bg-green-500 text-white text-sm font-bold px-3 py-1 rounded-full opacity-90">
          😊 Good
        </div>
      )}
      {offset < -30 && (
        <div className="absolute top-4 right-4 z-10 bg-red-500 text-white text-sm font-bold px-3 py-1 rounded-full opacity-90">
          😓 Again
        </div>
      )}
      {children}
    </div>
  );
}
