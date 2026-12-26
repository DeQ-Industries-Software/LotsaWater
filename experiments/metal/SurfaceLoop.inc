
    // The modal sums along X are independent of Y. Each sum keeps
    // the same operation order as in the original implementation.
    float modalCos[self->max_q], modalSin[self->max_q];
    for(int x=0;x<self->w;x++)
    {
        const float *sinX=&self->sin_px[x*self->max_p];
        const float *cosX=&self->cos_px[x*self->max_p];
        for(int q=0;q<self->max_q;q++)
        {
            float sumCos=0, sumSin=0;
            const float *amplitude=&self->ampl[q*self->max_p];
            for(int p=0;p<self->max_p;p++)
            {
                sumSin+=amplitude[p]*sinX[p];
                sumCos+=amplitude[p]*cosX[p];
            }
            modalCos[q]=sumCos;
            modalSin[q]=sumSin;
        }
        for(int y=0;y<self->h;y++)
        {
            const float *cosY=&self->cos_qy[y*self->max_q];
            const float *sinY=&self->sin_qy[y*self->max_q];
            float height=0, slopeX=0, slopeY=0;
            for(int q=0;q<self->max_q;q++)
            {
                slopeX+=modalSin[q]*cosY[q];
                slopeY+=modalCos[q]*sinY[q];
                height+=modalCos[q]*cosY[q];
            }
            i=y*self->w+x;
            self->z[i]=height;
            self->n[i].x=slopeX;
            self->n[i].y=slopeY;
        }
    }
