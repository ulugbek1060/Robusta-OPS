import React from 'react';
import ReactDOM from 'react-dom/client';
import OwnerApp from './OwnerApp';
import '../styles/global.css';

ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>
    <OwnerApp />
  </React.StrictMode>
);
