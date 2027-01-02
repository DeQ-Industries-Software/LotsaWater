	// Adjacent lanes evaluate independent columns. Accumulate p and q in
	// their original order so each vertex keeps the same rounding.
	enum { B = 16 };
	float sx[self->max_q][B], cx[self->max_q][B];
	for(int x=0;x<self->w;x+=B)
	{
		int count=self->w-x < B ? self->w-x : B;
		for(int q=0;q<self->max_q;q++)
		{
			for(int k=0;k<B;k++) sx[q][k]=cx[q][k]=0;
			for(int p=0;p<self->max_p;p++)
			{
				float a=self->ampl[q*self->max_p+p];
				int j=p*self->w+x;
				for(int k=0;k<count;k++)
				{
					sx[q][k]+=a*self->sin_px[j+k];
					cx[q][k]+=a*self->cos_px[j+k];
				}
			}
		}
		for(int y=0;y<self->h;y++)
		{
			float z[B]={0},nx[B]={0},ny[B]={0};
			for(int q=0;q<self->max_q;q++)
			{
				float sn=self->sin_qy[y*self->max_q+q];
				float cs=self->cos_qy[y*self->max_q+q];
				for(int k=0;k<B;k++)
				{
					nx[k]+=sx[q][k]*cs;
					ny[k]+=cx[q][k]*sn;
					z[k]+=cx[q][k]*cs;
				}
			}
			for(int k=0;k<count;k++)
			{
				int j=y*self->w+x+k;
				self->z[j]=z[k];
				self->n[j].x=nx[k];
				self->n[j].y=ny[k];
			}
		}
	}
